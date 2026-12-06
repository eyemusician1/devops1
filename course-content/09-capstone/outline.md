# Module 09: Capstone

## Goal
Combine everything: take a small application from source code to a monitored deployment, fully automated and documented.

## Required pieces
- Application repository with a clear branching workflow (Module 02)
- Containerized app (Module 04)
- CI/CD pipeline producing a tagged image (Module 05)
- Deployment to a local Kubernetes cluster (Module 06)
- Infrastructure defined as code (Module 07)
- Metrics, dashboard, alert, and SLO (Module 08)
- README, architecture diagram, runbook, and a short postmortem

## Moodle activities
- Assignment: final submission (repo links and a short write-up)
- Checklist: self-assessment against the rubric below

## Rubric (self-assessment)
| Area | Evidence |
|---|---|
| Automation | One command or merge deploys the system |
| Reproducibility | Everything rebuilds from the repository |
| Reliability | Health checks, rollback, and backups proven |
| Observability | You can answer "is it healthy?" from a dashboard |
| Documentation | Someone else could operate it from the runbook |
