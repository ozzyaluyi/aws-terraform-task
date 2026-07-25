# Root module. Composition only, no resources of its own.

module "network" {
  source = "./modules/network"

  project_name = var.project_name
  vpc_cidr     = var.vpc_cidr
}

module "web" {
  source = "./modules/web"

  project_name      = var.project_name
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  instance_type     = var.instance_type
  allowed_http_cidr = var.allowed_http_cidr
}

module "serverless" {
  source = "./modules/serverless"

  project_name = var.project_name
}
