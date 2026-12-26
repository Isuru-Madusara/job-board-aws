locals {
  albs = {
    web = { internal = false, subnets = "public", sg = "external-alb", port = 80 }
    app = { internal = true, subnets = "app", sg = "internal-alb", port = 4000 }
  }
}

resource "aws_lb" "main" {
  for_each           = local.albs
  name               = "jobs-${each.key}"
  internal           = each.value.internal
  load_balancer_type = "application"
  subnets            = local.subnet_ids[each.value.subnets]
  security_groups    = [aws_security_group.main[each.value.sg].id]
}

resource "aws_lb_target_group" "main" {
  for_each             = local.albs
  name                 = "jobs-${each.key}"
  vpc_id               = aws_vpc.main.id
  protocol             = "HTTP"
  port                 = each.value.port
  deregistration_delay = 30
  health_check {
    path                = "/health"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_listener" "main" {
  for_each          = local.albs
  load_balancer_arn = aws_lb.main[each.key].arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main[each.key].arn
  }
}

output "site_url" {
  value = "http://${aws_lb.main["web"].dns_name}"
}
