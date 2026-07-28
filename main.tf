# Just wires the modules together, no resources here.

locals {
  # Environment goes in the name so dev and prod can sit in the same account
  # without fighting over resource names.
  name_prefix = "${var.project_name}-${var.environment}"
}

module "network" {
  source = "./modules/network"

  project_name = local.name_prefix
  vpc_cidr     = var.vpc_cidr
}

module "web" {
  source = "./modules/web"

  project_name      = local.name_prefix
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  instance_type     = var.instance_type
  allowed_http_cidr = var.allowed_http_cidr
}

module "serverless" {
  source = "./modules/serverless"

  project_name = local.name_prefix
}
