locals {
  rules = {
    web_from_external_alb = { to = "web", from = "external-alb", port = 80 }
    internal_alb_from_web = { to = "internal-alb", from = "web", port = 80 }
    app_from_internal_alb = { to = "app", from = "internal-alb", port = 4000 }
    db_from_app           = { to = "db", from = "app", port = 3306 }
    web_node_exporter     = { to = "web", from = "monitoring", port = 9100 }
    app_node_exporter     = { to = "app", from = "monitoring", port = 9100 }
    app_metrics           = { to = "app", from = "monitoring", port = 4000 }
  }
}

resource "aws_security_group" "main" {
  for_each = toset(["external-alb", "web", "internal-alb", "app", "db", "monitoring"])
  name     = "jobs-${each.key}"
  vpc_id   = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "internet" {
  security_group_id = aws_security_group.main["external-alb"].id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "tier" {
  for_each                     = local.rules
  security_group_id            = aws_security_group.main[each.value.to].id
  referenced_security_group_id = aws_security_group.main[each.value.from].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
}

resource "aws_vpc_security_group_egress_rule" "all" {
  for_each          = aws_security_group.main
  security_group_id = each.value.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
