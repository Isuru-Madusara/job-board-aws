locals {
  subnets = {
    public-a = { cidr = "10.0.1.0/24", az = "us-east-1a", tier = "public" }
    public-b = { cidr = "10.0.2.0/24", az = "us-east-1b", tier = "public" }
    app-a    = { cidr = "10.0.11.0/24", az = "us-east-1a", tier = "app" }
    app-b    = { cidr = "10.0.12.0/24", az = "us-east-1b", tier = "app" }
    db-a     = { cidr = "10.0.21.0/24", az = "us-east-1a", tier = "db" }
    db-b     = { cidr = "10.0.22.0/24", az = "us-east-1b", tier = "db" }
  }
  subnet_ids = {
    for tier in ["public", "app", "db"] :
    tier => [for name, s in local.subnets : aws_subnet.main[name].id if s.tier == tier]
  }
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "jobs-vpc" }
}

resource "aws_subnet" "main" {
  for_each                = local.subnets
  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = each.value.tier == "public"
  tags                    = { Name = "jobs-${each.key}" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.main["public-a"].id
  depends_on    = [aws_internet_gateway.main]
}

resource "aws_route_table" "main" {
  for_each = toset(["public", "app", "db"])
  vpc_id   = aws_vpc.main.id
  tags     = { Name = "jobs-${each.key}" }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.main["public"].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route" "app_nat" {
  route_table_id         = aws_route_table.main["app"].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

resource "aws_route_table_association" "main" {
  for_each       = local.subnets
  subnet_id      = aws_subnet.main[each.key].id
  route_table_id = aws_route_table.main[each.value.tier].id
}
