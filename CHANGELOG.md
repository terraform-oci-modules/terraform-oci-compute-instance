# Changelog

All notable changes to this project will be documented in this file.

## [0.5.1](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.5.0...v0.5.1) (2026-12-28)

### Bug Fixes

* Keep volume and VNIC attachments when an NSG is added ([#9](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/issues/9)) ([5783a13](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/5783a1336fc3d2b26ccb603c3e925cc281811c43))

## [0.5.0](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.4.0...v0.5.0) (2026-10-18)

### Features

* Replace instance_initiated_shutdown_behavior with recovery_action and fix cloud agent plugin names ([#6](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/issues/6)) ([7294f34](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/7294f34d2d181c145bda5759fd7b5464c9b67665))

## [0.4.0](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.3.2...v0.4.0) (2026-08-21)

### Features

* Add reserved public IP support for secondary network interfaces ([#5](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/issues/5)) ([d4670d4](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/d4670d41c1c0363eab9a577a5d67f3b59151b102))

## [0.3.2](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.3.1...v0.3.2) (2026-08-16)

### Bug Fixes

* Exclude deprecated attributes from instance_all_attributes ([87ff2bd](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/87ff2bd06753fa823e67ee319f18794a7a0ef017))

## [0.3.1](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.3.0...v0.3.1) (2026-08-16)

### Bug Fixes

* Sensitive output bug + bump required_version to 1.7 with mock tests ([83c3a98](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/83c3a981426b73765873ddb0a2c93f94566dedaf))

## [0.3.0](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.2.0...v0.3.0) (2026-08-09)

### Features

* Consolidate boot volume settings and require VCN 0.7 ([#2](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/issues/2)) ([a1f60d1](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/a1f60d1bb7bddb7bb8c52c09bfc2d3c080c8e4fd))

## [0.2.0](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.1.0...v0.2.0) (2026-08-03)

### Features

* Add secondary_network_interface support ([#1](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/issues/1)) ([e906b81](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/e906b811827850b53ce5e28406ed1b96cf04d3c8))

## [0.1.0](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/compare/v0.0.0...v0.1.0) (2026-05-26)

### Features

* initial implementation of terraform-oci-compute-instance ([9266951](https://github.com/terraform-oci-modules/terraform-oci-compute-instance/commit/9266951c6807e8d20f1bf4f06e5debd393f44e68))
