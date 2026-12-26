# Failure test: terminate one app server

- Date: 26 December 2026
- Action: terminated 1 of 2 app servers while sending a request about every 2-3 seconds
- Result: 24 of 26 requests succeeded, 2 timed out
- Errors stopped after about 20 seconds, with no manual action
- Auto Scaling launched a replacement server in: ___ minutes

Why 2 requests failed: the load balancer kept sending some traffic to the
terminated server until it was removed from the target group.
