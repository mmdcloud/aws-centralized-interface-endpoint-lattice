region       = "us-east-1"
project_name = "centralized-privatelink"
environment  = "prod"
azs          = ["us-east-1a", "us-east-1b", "us-east-1c"]

# Shared Services VPC hosting centralized Interface VPC Endpoints and the VPC Lattice Resource Gateway
shared_services_vpc = {
  cidr                     = "10.0.0.0/16"
  endpoint_subnets         = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  resource_gateway_subnets = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
}

# Consumer VPCs matching the diagram:
# - consumer-vpc-1 & consumer-vpc-2: Service network VPC association (Lattice-managed PHZ)
# - consumer-vpc-3: Service network endpoint (ENI IPs from VPC CIDR for DX/VPN/cross-Region or multi-SN VPCs)
consumer_vpcs = {
  consumer-vpc-1 = {
    cidr            = "10.1.0.0/16"
    private_subnets = ["10.1.4.0/24", "10.1.5.0/24", "10.1.6.0/24"]
    connection_type = "vpc_association"
    account_label   = "Consumer VPC 1"
  }
  consumer-vpc-2 = {
    cidr            = "10.2.0.0/16"
    private_subnets = ["10.2.4.0/24", "10.2.5.0/24", "10.2.6.0/24"]
    connection_type = "vpc_association"
    account_label   = "Consumer VPC 2"
  }
  consumer-vpc-3 = {
    cidr                  = "10.3.0.0/16"
    private_subnets       = ["10.3.4.0/24", "10.3.5.0/24", "10.3.6.0/24"]
    connection_type       = "service_network_endpoint"
    external_client_cidrs = []
    account_label         = "Consumer VPC 3"
  }
}

# Centralized Interface VPC Endpoints exposed via DNS-based VPC Lattice Resource Configurations
interface_endpoints = {
  secretsmanager = {
    service_name_suffix  = "secretsmanager"
    custom_domain_prefix = "secretsmanager"
    port_ranges          = ["443"]
    protocol             = "TCP"
    verify_domain        = false
  }
  ssm = {
    service_name_suffix  = "ssm"
    custom_domain_prefix = "ssm"
    port_ranges          = ["443"]
    protocol             = "TCP"
    verify_domain        = false
  }
  ssmmessages = {
    service_name_suffix  = "ssmmessages"
    custom_domain_prefix = "ssmmessages"
    port_ranges          = ["443"]
    protocol             = "TCP"
    verify_domain        = false
  }
  ec2messages = {
    service_name_suffix  = "ec2messages"
    custom_domain_prefix = "ec2messages"
    port_ranges          = ["443"]
    protocol             = "TCP"
    verify_domain        = false
  }
}

# VPC Lattice Resource Gateway & Service Network settings
resource_gateway_ip_address_type        = "IPV4"
resource_gateway_ipv4_addresses_per_eni = 16
service_network_auth_type               = "NONE"
enable_lattice_access_logs              = true
lattice_access_logs_retention_days      = 30

# Multi-account RAM Sharing (add AWS Account IDs, OU ARNs, or Org ARN for external consumer accounts)
ram_principals                = []
ram_allow_external_principals = false
organization_id               = null

# Observability & Workloads
enable_vpc_flow_logs       = true
flow_logs_retention_days   = 30
enable_workload_instances  = true
enable_ssm_session_manager = true
workload_instance_type     = "t3.micro"
