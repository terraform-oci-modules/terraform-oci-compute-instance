locals {
  create = var.create

  # Resolve AD number (1/2/3) → full tenancy-specific AD name.
  availability_domains = data.oci_identity_availability_domains.this.availability_domains
  availability_domain  = local.availability_domains[var.availability_domain - 1].name

  # Flex shape detection - shapes ending in ".Flex" require shape_config block.
  shape_is_flex = can(regex("\\.Flex$", var.shape))

  # Merged NSG list: user-supplied existing NSGs + the NSG created by this module.
  all_nsg_ids = compact(concat(
    var.nsg_ids,
    var.create_nsg ? [oci_core_network_security_group.this[0].id] : []
  ))

  # IDs of whichever instance exists. Not through local.instance: its try() makes the
  # whole object unknown when one attribute is (a new NSG, for example), and an
  # unknown instance ID replaces every volume and VNIC attachment.
  instance_id    = one(concat(oci_core_instance.ignore_image[*].id, oci_core_instance.this[*].id))
  boot_volume_id = one(concat(oci_core_instance.ignore_image[*].boot_volume_id, oci_core_instance.this[*].boot_volume_id))

  # Canonical instance reference for outputs - works whether lifecycle ignore or not.
  instance = try(
    oci_core_instance.ignore_image[0],
    oci_core_instance.this[0],
    null
  )

  # Cloud-agent plugin list, merging defaults with user overrides.
  # OCI API uses exact plugin names; map keys use underscored aliases for HCL ergonomics.
  plugin_name_map = {
    monitoring              = "Compute Instance Monitoring"
    bastion                 = "Bastion"
    run_command             = "Compute Instance Run Command"
    os_management_hub       = "OS Management Hub Agent"
    custom_logs             = "Custom Logs Monitoring"
    vulnerability_scanning  = "Vulnerability Scanning"
    block_volume_mgmt       = "Block Volume Management"
    management              = "Management Agent"
    java_management_service = "Oracle Java Management Service"
    cloud_guard             = "Cloud Guard Workload Protection"
    fleet_management        = "Fleet Application Management Service"
    weblogic_management     = "WebLogic Management Service"
    rdma_gpu_monitoring     = "Compute RDMA GPU Monitoring"
    hpc_rdma_auto_config    = "Compute HPC RDMA Auto-Configuration"
    hpc_rdma_authentication = "Compute HPC RDMA Authentication"
    # Deprecated: OS Management Service was retired in favor of OS Management
    # Hub, so the old alias now enables its replacement.
    osms = "OS Management Hub Agent"
  }

  # Grouped by OCI plugin name so two keys naming the same plugin (osms and
  # os_management_hub, or an alias and its full name) reach the precondition on
  # the instance instead of failing here with a bare duplicate-key error.
  plugin_states = {
    for alias, state in var.cloud_agent_plugins :
    lookup(local.plugin_name_map, alias, alias) => state...
  }
  resolved_plugins = { for name, states in local.plugin_states : name => states[0] }
  duplicate_plugins = [
    for name, states in local.plugin_states : name if length(states) > 1
  ]

  # Freeform tag merge helpers
  instance_tags = merge(
    { "Name" = var.name },
    var.tags,
    var.instance_tags,
  )
  instance_defined_tags = merge(var.defined_tags, var.instance_defined_tags)

}

################################################################################
# Data Sources
################################################################################

data "oci_identity_availability_domains" "this" {
  compartment_id = var.compartment_id
}

# VNIC attachments - needed to look up primary VNIC details (public IP, VNIC ID).
data "oci_core_vnic_attachments" "this" {
  count = local.create ? 1 : 0

  compartment_id      = var.compartment_id
  availability_domain = local.availability_domain
  instance_id         = local.instance_id

  depends_on = [
    oci_core_instance.this,
    oci_core_instance.ignore_image,
  ]
}

# Primary private IP - required to attach a reserved public IP to the VNIC.
data "oci_core_private_ips" "this" {
  count = local.create && var.create_reserved_public_ip ? 1 : 0

  vnic_id = data.oci_core_vnic_attachments.this[0].vnic_attachments[0].vnic_id

  depends_on = [data.oci_core_vnic_attachments.this]
}

# Windows instance credentials (username + encrypted password).
data "oci_core_instance_credentials" "this" {
  count = local.create && var.is_windows_instance ? 1 : 0

  instance_id = local.instance_id

  depends_on = [
    oci_core_instance.this,
    oci_core_instance.ignore_image,
  ]
}

################################################################################
# Instance - standard (tracks image changes)
################################################################################

resource "oci_core_instance" "this" {
  count = local.create && !var.ignore_image_changes ? 1 : 0

  compartment_id      = var.compartment_id
  availability_domain = local.availability_domain
  display_name        = var.name
  shape               = var.shape

  dynamic "shape_config" {
    for_each = local.shape_is_flex ? [var.shape_config] : []
    content {
      ocpus                     = shape_config.value.ocpus
      memory_in_gbs             = shape_config.value.memory_in_gbs
      baseline_ocpu_utilization = shape_config.value.baseline_ocpu_utilization
    }
  }

  source_details {
    source_id               = var.source_id
    source_type             = var.source_type
    boot_volume_size_in_gbs = var.boot_volume.size_in_gbs
    boot_volume_vpus_per_gb = var.boot_volume.vpus_per_gb
    kms_key_id              = var.boot_volume.kms_key_id
  }

  create_vnic_details {
    subnet_id              = var.subnet_id
    assign_public_ip       = var.assign_public_ip
    assign_ipv6ip          = var.assign_ipv6ip
    private_ip             = var.private_ip
    hostname_label         = var.hostname_label
    skip_source_dest_check = !var.source_dest_check
    nsg_ids                = local.all_nsg_ids
    display_name           = var.name

    dynamic "ipv6address_ipv6subnet_cidr_pair_details" {
      for_each = var.ipv6address_ipv6subnet_cidr_pair_details
      content {
        ipv6subnet_cidr = ipv6address_ipv6subnet_cidr_pair_details.value.ipv6subnet_cidr
        ipv6address     = ipv6address_ipv6subnet_cidr_pair_details.value.ipv6address
      }
    }
  }

  metadata = merge(
    var.ssh_authorized_keys != null ? { ssh_authorized_keys = var.ssh_authorized_keys } : {},
    var.user_data != null ? { user_data = var.user_data } : {},
    var.extended_metadata,
  )

  agent_config {
    is_monitoring_disabled   = var.is_monitoring_disabled
    is_management_disabled   = var.is_management_disabled
    are_all_plugins_disabled = var.are_all_plugins_disabled

    dynamic "plugins_config" {
      for_each = local.resolved_plugins
      content {
        name          = plugins_config.key
        desired_state = plugins_config.value
      }
    }
  }

  dynamic "availability_config" {
    for_each = var.recovery_action != null ? [1] : []
    content {
      recovery_action = var.recovery_action
    }
  }

  dynamic "preemptible_instance_config" {
    for_each = var.preemptible_instance_config != null ? [var.preemptible_instance_config] : []
    content {
      preemption_action {
        type                 = preemptible_instance_config.value.action
        preserve_boot_volume = preemptible_instance_config.value.preserve_boot_volume_on_termination
      }
    }
  }

  instance_options {
    are_legacy_imds_endpoints_disabled = var.metadata_options.is_http_tokens_enabled
  }

  dedicated_vm_host_id                = var.dedicated_vm_host_id
  capacity_reservation_id             = var.capacity_reservation_id
  fault_domain                        = var.fault_domain
  is_pv_encryption_in_transit_enabled = var.is_pv_encryption_in_transit_enabled
  ipxe_script                         = var.ipxe_script
  state                               = var.instance_state
  preserve_boot_volume                = var.boot_volume.preserve

  freeform_tags = local.instance_tags
  defined_tags  = local.instance_defined_tags

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = lookup(timeouts.value, "create", null)
      update = lookup(timeouts.value, "update", null)
      delete = lookup(timeouts.value, "delete", null)
    }
  }

  lifecycle {
    ignore_changes = [defined_tags, freeform_tags]

    precondition {
      condition     = length(local.duplicate_plugins) == 0
      error_message = "cloud_agent_plugins sets these plugins more than once, through different keys for the same plugin (osms is an alias of os_management_hub): ${join(", ", local.duplicate_plugins)}."
    }
  }
}

################################################################################
# Instance - ignore image/source changes (maps to ignore_ami_changes)
################################################################################

resource "oci_core_instance" "ignore_image" {
  count = local.create && var.ignore_image_changes ? 1 : 0

  compartment_id      = var.compartment_id
  availability_domain = local.availability_domain
  display_name        = var.name
  shape               = var.shape

  dynamic "shape_config" {
    for_each = local.shape_is_flex ? [var.shape_config] : []
    content {
      ocpus                     = shape_config.value.ocpus
      memory_in_gbs             = shape_config.value.memory_in_gbs
      baseline_ocpu_utilization = shape_config.value.baseline_ocpu_utilization
    }
  }

  source_details {
    source_id               = var.source_id
    source_type             = var.source_type
    boot_volume_size_in_gbs = var.boot_volume.size_in_gbs
    boot_volume_vpus_per_gb = var.boot_volume.vpus_per_gb
    kms_key_id              = var.boot_volume.kms_key_id
  }

  create_vnic_details {
    subnet_id              = var.subnet_id
    assign_public_ip       = var.assign_public_ip
    assign_ipv6ip          = var.assign_ipv6ip
    private_ip             = var.private_ip
    hostname_label         = var.hostname_label
    skip_source_dest_check = !var.source_dest_check
    nsg_ids                = local.all_nsg_ids
    display_name           = var.name

    dynamic "ipv6address_ipv6subnet_cidr_pair_details" {
      for_each = var.ipv6address_ipv6subnet_cidr_pair_details
      content {
        ipv6subnet_cidr = ipv6address_ipv6subnet_cidr_pair_details.value.ipv6subnet_cidr
        ipv6address     = ipv6address_ipv6subnet_cidr_pair_details.value.ipv6address
      }
    }
  }

  metadata = merge(
    var.ssh_authorized_keys != null ? { ssh_authorized_keys = var.ssh_authorized_keys } : {},
    var.user_data != null ? { user_data = var.user_data } : {},
    var.extended_metadata,
  )

  agent_config {
    is_monitoring_disabled   = var.is_monitoring_disabled
    is_management_disabled   = var.is_management_disabled
    are_all_plugins_disabled = var.are_all_plugins_disabled

    dynamic "plugins_config" {
      for_each = local.resolved_plugins
      content {
        name          = plugins_config.key
        desired_state = plugins_config.value
      }
    }
  }

  dynamic "availability_config" {
    for_each = var.recovery_action != null ? [1] : []
    content {
      recovery_action = var.recovery_action
    }
  }

  dynamic "preemptible_instance_config" {
    for_each = var.preemptible_instance_config != null ? [var.preemptible_instance_config] : []
    content {
      preemption_action {
        type                 = preemptible_instance_config.value.action
        preserve_boot_volume = preemptible_instance_config.value.preserve_boot_volume_on_termination
      }
    }
  }

  instance_options {
    are_legacy_imds_endpoints_disabled = var.metadata_options.is_http_tokens_enabled
  }

  dedicated_vm_host_id                = var.dedicated_vm_host_id
  capacity_reservation_id             = var.capacity_reservation_id
  fault_domain                        = var.fault_domain
  is_pv_encryption_in_transit_enabled = var.is_pv_encryption_in_transit_enabled
  ipxe_script                         = var.ipxe_script
  state                               = var.instance_state
  preserve_boot_volume                = var.boot_volume.preserve

  freeform_tags = local.instance_tags
  defined_tags  = local.instance_defined_tags

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = lookup(timeouts.value, "create", null)
      update = lookup(timeouts.value, "update", null)
      delete = lookup(timeouts.value, "delete", null)
    }
  }

  lifecycle {
    ignore_changes = [defined_tags, freeform_tags, source_details]

    precondition {
      condition     = length(local.duplicate_plugins) == 0
      error_message = "cloud_agent_plugins sets these plugins more than once, through different keys for the same plugin (osms is an alias of os_management_hub): ${join(", ", local.duplicate_plugins)}."
    }
  }
}

################################################################################
# Reserved Public IP  (maps to Elastic IP / EIP)
################################################################################

resource "oci_core_public_ip" "this" {
  # Create a new reserved IP, OR skip creation when attaching an existing one.
  count = local.create && var.create_reserved_public_ip ? 1 : 0

  compartment_id = var.compartment_id
  lifetime       = "RESERVED"
  display_name   = "${var.name}-public-ip"

  # Attach immediately to the primary private IP of the instance VNIC.
  private_ip_id = data.oci_core_private_ips.this[0].private_ips[0].id

  freeform_tags = merge({ "Name" = "${var.name}-public-ip" }, var.tags, var.reserved_public_ip_tags)
  defined_tags  = var.defined_tags

  lifecycle {
    ignore_changes = [defined_tags, freeform_tags]
  }
}
