output "transit_gateway_id" {
  description = "ID of the Transit Gateway"
  value       = aws_ec2_transit_gateway.this.id
}

output "transit_gateway_arn" {
  description = "ARN of the Transit Gateway"
  value       = aws_ec2_transit_gateway.this.arn
}

output "consumer_route_table_id" {
  description = "ID of the Consumer Transit Gateway Route Table"
  value       = aws_ec2_transit_gateway_route_table.consumer.id
}

output "shared_services_route_table_id" {
  description = "ID of the Shared Services Transit Gateway Route Table"
  value       = aws_ec2_transit_gateway_route_table.shared_services.id
}

output "shared_services_attachment_id" {
  description = "ID of the Shared Services VPC attachment"
  value       = aws_ec2_transit_gateway_vpc_attachment.shared_services.id
}

output "consumer_attachment_ids" {
  description = "Map of Consumer VPC attachment IDs"
  value       = { for k, v in aws_ec2_transit_gateway_vpc_attachment.consumers : k => v.id }
}

output "ram_resource_share_arn" {
  description = "ARN of the AWS RAM resource share for the Transit Gateway (if enabled)"
  value       = try(aws_ram_resource_share.tgw[0].arn, null)
}
