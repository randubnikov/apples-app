#!/usr/bin/env bash
# Run once in AWS CloudShell. Lets GitHub Actions deploy without access keys.
set -euo pipefail

repo="randubnikov/apples-app"
region="eu-central-1"
role="apples-app-deploy"
issuer="token.actions.githubusercontent.com"
account=$(aws sts get-caller-identity --query Account --output text)
bucket="apples-app-tfstate-$account"
provider="arn:aws:iam::$account:oidc-provider/$issuer"

# Repos created after July 15, 2026 have numeric IDs in their OIDC subject
subject=$(curl -fsS "https://api.github.com/repos/$repo" |
  jq -r '"repo:\(.owner.login)@\(.owner.id)/\(.name)@\(.id):ref:refs/heads/main"')

echo "1/3 Terraform state bucket"
if ! aws s3api head-bucket --bucket "$bucket" 2>/dev/null; then
  aws s3 mb "s3://$bucket" --region "$region"
fi
aws s3api put-bucket-versioning --bucket "$bucket" \
  --versioning-configuration Status=Enabled

echo "2/3 Trust GitHub as an identity provider"
if ! aws iam get-open-id-connect-provider \
  --open-id-connect-provider-arn "$provider" >/dev/null 2>&1; then
  aws iam create-open-id-connect-provider \
    --url "https://$issuer" --client-id-list sts.amazonaws.com >/dev/null
fi

echo "3/3 Deploy role, only for the main branch of $repo"
trust=$(jq -n --arg p "$provider" --arg s "$subject" --arg i "$issuer" '{
  Version: "2012-10-17",
  Statement: [{
    Effect: "Allow",
    Principal: { Federated: $p },
    Action: "sts:AssumeRoleWithWebIdentity",
    Condition: { StringEquals: {
      ($i + ":aud"): "sts.amazonaws.com",
      ($i + ":sub"): $s
    } }
  }]
}')
if aws iam get-role --role-name "$role" >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name "$role" --policy-document "$trust"
else
  aws iam create-role --role-name "$role" \
    --assume-role-policy-document "$trust" >/dev/null
fi
aws iam attach-role-policy --role-name "$role" \
  --policy-arn arn:aws:iam::aws:policy/AmazonEC2FullAccess
state=$(jq -n --arg b "arn:aws:s3:::$bucket" '{
  Version: "2012-10-17",
  Statement: [
    { Effect: "Allow", Action: "s3:ListBucket", Resource: $b },
    { Effect: "Allow",
      Action: ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"],
      Resource: ($b + "/*") }
  ]
}')
aws iam put-role-policy --role-name "$role" \
  --policy-name terraform-state --policy-document "$state"

echo "DONE"
