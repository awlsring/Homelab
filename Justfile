# Import CDK8S resources and store in the imports directory
cdk8s-import:
    cdk8s import -o kubernetes/src/imports

tf-fmt:
    tofu fmt -recursive terraform
    tofu fmt -check -diff - < terraform/backend.hcl

tf-validate:
    bash scripts/terraform.sh validate

tf-init stack:
    bash scripts/terraform.sh init {{quote(stack)}}

tf-plan stack:
    bash scripts/terraform.sh plan {{quote(stack)}}

tf-apply stack:
    bash scripts/terraform.sh apply {{quote(stack)}}

tf-import stack address id:
    bash scripts/terraform.sh import {{quote(stack)}} {{quote(address)}} {{quote(id)}}

tf-check-state:
    bash scripts/terraform.sh check-state
