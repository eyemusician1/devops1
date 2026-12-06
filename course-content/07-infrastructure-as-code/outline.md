# Module 07: Infrastructure as Code

## Learning objectives
- Describe infrastructure declaratively and keep it in version control.
- Use Terraform and understand state.
- Know where configuration management and Crossplane fit.

## Topics
- Declarative vs imperative
- Terraform: providers, resources, variables, outputs, modules, state
- Plan and apply workflow, drift detection
- Configuration management with Ansible
- Crossplane and control-plane based provisioning
- Policy as code and code review for infrastructure

## Hands-on lab
Use Terraform to provision local resources (for example containers or a kind cluster). Change the code, review the plan, apply, and detect drift after a manual change.

## Moodle activities
- Page: state and drift explained
- Quiz: plan output reading
- Assignment: repository with a clean `terraform plan`

## Done when
- The environment can be destroyed and rebuilt from code alone.
