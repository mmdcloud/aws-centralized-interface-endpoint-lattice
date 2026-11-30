output "shared_services_vpc" {
  description = "Shared Services VPC identifiers and subnets"
  value = {
    vpc_id                   = module.shared_services_vpc.vpc_id
    cidr_block               = module.shared_services_vpc.vpc_cidr_block
    endpoint_subnets         = module.shared_services_vpc.private_subnets
    resource_gateway_subnets = module.shared_services_vpc.intra_subnets
  }
}

output "consumer_vpcs" {
  description = "Consumer VPC identifiers, subnets, and VPC Lattice connection types"
  value = {
    for k, v in module.consumer_vpcs : k => {
      vpc_id          = v.vpc_id
      cidr_block      = v.vpc_cidr_block
      private_subnets = v.private_subnets
      connection_type = var.consumer_vpcs[k].connection_type
    }
  }
}

output "vpc_endpoints" {
  description = "Centralized Interface VPC Endpoints in the Shared Services VPC"
  value       = module.vpc_endpoints.endpoints
}

output "vpc_lattice_resource_gateway" {
  description = "VPC Lattice Resource Gateway and DNS-based Resource Configurations in the Shared Services VPC"
  value = {
    resource_gateway_id     = module.vpc_lattice_resource_gateway.resource_gateway_id
    resource_gateway_arn    = module.vpc_lattice_resource_gateway.resource_gateway_arn
    resource_gateway_status = module.vpc_lattice_resource_gateway.resource_gateway_status
    resource_configurations = module.vpc_lattice_resource_gateway.resource_configurations
    custom_domain_names     = module.vpc_lattice_resource_gateway.custom_domain_names
    ram_resource_share_arn  = module.vpc_lattice_resource_gateway.ram_resource_share_arn
  }
}

output "vpc_lattice_service_network" {
  description = "Amazon VPC Lattice Service Network, associations, Service Network Endpoints, and access logs"
  value = {
    service_network_id          = module.vpc_lattice_service_network.service_network_id
    service_network_arn         = module.vpc_lattice_service_network.service_network_arn
    resource_association_ids    = module.vpc_lattice_service_network.resource_association_ids
    vpc_association_ids         = module.vpc_lattice_service_network.vpc_association_ids
    service_network_endpoints   = module.vpc_lattice_service_network.service_network_endpoints
    access_log_group_arn        = module.vpc_lattice_service_network.access_log_group_arn
    access_log_subscription_arn = module.vpc_lattice_service_network.access_log_subscription_arn
    ram_resource_share_arn      = module.vpc_lattice_service_network.ram_resource_share_arn
  }
}

output "vpc_flow_logs" {
  description = "VPC Flow Log IDs and CloudWatch Log Group ARNs (if enabled)"
  value = var.enable_vpc_flow_logs ? {
    flow_log_ids   = module.vpc_flow_logs[0].flow_log_ids
    log_group_arns = module.vpc_flow_logs[0].log_group_arns
  } : null
}

output "consumer_workload_instances" {
  description = "Consumer VPC workload instance IDs and private IPs (if enabled)"
  value = {
    for k, v in module.consumer_workloads : k => {
      id                  = v.id
      private_ip          = v.private_ip
      ssm_session_command = var.enable_ssm_session_manager ? "aws ssm start-session --target ${v.id}" : null
    }
  }
}
