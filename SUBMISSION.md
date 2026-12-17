# Submission checklist

The strict original grader awarded **100/100** on 17 December 2026. Submit TaskFlow-submission.zip from Downloads through the course portal. It includes source, documentation, the original grader, the strict JSON, JUnit and log, live monitoring evidence and eight browser screenshots. The archive omits machine secrets, the local SSH settings, Terraform state and plans. The Grafana password is omitted from the archived configuration. Use the original local checkout for any regrading.

Read PROGRESS.md for the architecture and scorecard, CHECKS.md for each test and VIVA.md for written answers. Confirm that the portal accepts ZIP and add any required student identification there. No upload or remote push has been performed. The live Terraform stack remains available for demonstration. Teardown requires separate approval.

## Screenshot inventory

The captured files in reports are lab1.png through lab5.png, targets.png, alerts.png and grafana.png. They show the five live UIs, target health, firing alert and dashboard. The matching terminal evidence is in the grader log. If literal terminal screenshots are required, use the checklist below.

Use Win+Shift+S for the terminal or browser. Save each capture with its lab number. Include the command, result and resource name. Hide passwords, private keys, tokens and unrelated desktop content.

| Lab | Evidence to capture |
|---|---|
|1|docker compose ps, docker compose exec frontend nginx -t, http://127.0.0.1/ and /health, smoke result and Lab 1 grader totals|
|2|docker image ls, multipass list, multipass exec ssed-taskflow -- sudo ufw status, VM IP in browser and Lab 2 totals|
|3|Terraform validation, plan and apply summary, metadata update, state list, zero changes and http://127.0.0.1:8082/health. Never submit a raw plan or state|
|4|kubectl get pods,svc,pvc -n default and HTTP via kubectl -n default port-forward svc/ssed-frontend-svc 8081:80 at http://127.0.0.1:8081/. Capture the approved TC4.6 result|
|5|helm history ssed-release -n ssed-demo, v2 badge via kubectl -n ssed-demo port-forward svc/ssed-frontend-svc 8083:80 at http://127.0.0.1:8083/. Capture temporary release revision 3 and uninstall checks TC5.5 and TC5.6|
|6|http://127.0.0.1:9090/targets, /alerts and http://127.0.0.1:3002/d/taskflow. Open the dashboard during the 401 test. Use the last 15 minutes to see the spike|

## Final review

- [x] All 38 cases passed in the strict run with zero skipped.
- [x] Original grader checked against Git. JSON, XML and log retained.
- [x] Configuration committed locally by lab. Existing unrelated edits preserved.
- [x] Demo release retained separately from the temporary lifecycle namespace.
- [ ] Obtain approval before any Terraform destroy. Save the destroy log separately if approved.
- [ ] Upload only the reviewed archive and any course-specific extra evidence.
