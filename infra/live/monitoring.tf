resource "aws_instance" "monitoring" {
  ami                         = data.aws_ssm_parameter.ami.insecure_value
  instance_type               = "t3.small"
  subnet_id                   = aws_subnet.main["app-a"].id
  vpc_security_group_ids      = [aws_security_group.main["monitoring"].id]
  iam_instance_profile        = aws_iam_instance_profile.main["monitoring"].name
  user_data                   = file("${path.module}/monitoring.sh")
  user_data_replace_on_change = true
  tags                        = { Name = "jobs-monitoring", Role = "monitoring" }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  depends_on = [
    aws_route.app_nat, aws_route_table_association.main,
    aws_iam_role_policy_attachment.session_manager, aws_vpc_security_group_egress_rule.all,
  ]
}

output "monitoring_id" {
  value = aws_instance.monitoring.id
}
