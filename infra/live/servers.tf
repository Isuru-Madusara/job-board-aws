locals {
  user_data = {
    web = templatefile("${path.module}/web.sh.tftpl", {
      registry = local.registry
      api_host = aws_lb.main["app"].dns_name
    })
    app = templatefile("${path.module}/app.sh.tftpl", {
      registry   = local.registry
      db_host    = aws_db_instance.main.address
      secret_arn = aws_db_instance.main.master_user_secret[0].secret_arn
    })
  }
  server_subnets = { web = "public", app = "app" }
}

resource "aws_launch_template" "main" {
  for_each               = local.server_subnets
  name                   = "jobs-${each.key}"
  image_id               = data.aws_ssm_parameter.ami.insecure_value
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.main[each.key].id]
  user_data              = base64encode(local.user_data[each.key])
  iam_instance_profile {
    name = aws_iam_instance_profile.main[each.key].name
  }
  metadata_options {
    http_tokens = "required"
  }
}

resource "aws_autoscaling_group" "main" {
  for_each                  = local.server_subnets
  name                      = "jobs-${each.key}"
  min_size                  = 2
  desired_capacity          = 2
  max_size                  = 3
  vpc_zone_identifier       = local.subnet_ids[each.value]
  target_group_arns         = [aws_lb_target_group.main[each.key].arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.main[each.key].id
    version = aws_launch_template.main[each.key].latest_version
  }

  dynamic "tag" {
    for_each = { Name = "jobs-${each.key}", Project = "job-board", Role = each.key }
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  lifecycle {
    ignore_changes = [desired_capacity]
  }

  depends_on = [
    aws_route.public_internet, aws_route.app_nat, aws_route_table_association.main,
    aws_iam_role_policy_attachment.session_manager, aws_iam_role_policy_attachment.ecr_pull,
    aws_iam_role_policy.read_db_secret, aws_vpc_security_group_egress_rule.all,
    aws_vpc_security_group_ingress_rule.tier, aws_lb_listener.main,
  ]
}

resource "aws_autoscaling_policy" "cpu" {
  for_each               = local.server_subnets
  name                   = "cpu-60"
  autoscaling_group_name = aws_autoscaling_group.main[each.key].name
  policy_type            = "TargetTrackingScaling"
  target_tracking_configuration {
    target_value = 60
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
  }
}
