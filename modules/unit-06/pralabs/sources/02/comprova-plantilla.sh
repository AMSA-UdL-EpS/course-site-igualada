#!/usr/bin/env bash
# comprova-plantilla.sh — revisa que infra/app.yaml compleix el contracte de la pràctica 2
# i les restriccions del Learner Lab ABANS de fer push.
# Ús (des de l'arrel del repositori):  bash comprova-plantilla.sh [infra/app.yaml]
set -u
T=${1:-infra/app.yaml}
errors=0
ko() { echo "  ✗ $*"; errors=$((errors + 1)); }
ok() { echo "  ✓ $*"; }

[ -f "$T" ] || { echo "No trobo $T"; exit 1; }
echo "Comprovant $T"

echo "· Sintaxi i bones pràctiques (cfn-lint)"
if command -v cfn-lint > /dev/null; then
  if cfn-lint -i W3002 -- "$T"; then ok "cfn-lint sense errors"; else ko "cfn-lint ha trobat problemes (a dalt)"; fi
else
  echo "  ! cfn-lint no està instal·lat: pip install cfn-lint"
fi

echo "· Restriccions del Learner Lab"
grep -nE "Type: *['\"]?AWS::IAM::" "$T" && ko "Hi ha recursos AWS::IAM::* (no es poden crear al Learner Lab)" || ok "Cap recurs d'IAM"
grep -nE "AWS::Serverless|Transform:" "$T" && ko "Fa servir SAM o macros" || ok "CloudFormation pur"
grep -nE "AWS::EC2::(NatGateway|InternetGateway)" "$T" && ko "Hi ha NAT o Internet Gateway (la VPC ha de ser privada)" || ok "Sense NAT ni Internet Gateway"
grep -nE "PubliclyAccessible: *true" "$T" && ko "RDS és públic" || ok "RDS no és públic"
grep -nE "us-east-1|us-west-2" "$T" && ko "Regió escrita a mà: feu servir \${AWS::Region}" || ok "Sense regions fixes"

echo "· Contracte amb la pipeline"
for p in ProjectName LabRoleArn; do
  grep -qE "^  $p:" "$T" && ok "Paràmetre $p" || ko "Falta el paràmetre $p"
done
for o in SiteUrl SiteBucketName DistributionId ApiUrl UserPoolId UserPoolClientId CognitoDomainUrl; do
  grep -qE "^  $o:" "$T" && ok "Output $o" || ko "Falta l'output $o"
done
grep -qE "Code: *\.\./backend" "$T" && ok "Code: ../backend" || ko "La Lambda ha de tenir Code: ../backend"
grep -qE "Runtime: *python3\.14" "$T" && ok "Runtime python3.14" || ko "Runtime ha de ser python3.14"
grep -qE "Handler: *app\.handler" "$T" && ok "Handler app.handler" || ko "Handler ha de ser app.handler"
grep -qE "FunctionName: *!Sub +['\"]?\\$\{ProjectName\}-api" "$T" && ok "FunctionName \${ProjectName}-api" || ko "FunctionName ha de ser \${ProjectName}-api"
grep -qE "DBInstanceIdentifier: *!Sub +['\"]?\\$\{ProjectName\}-db" "$T" && ok "DBInstanceIdentifier \${ProjectName}-db" || ko "DBInstanceIdentifier ha de ser \${ProjectName}-db"

echo
if [ "$errors" -eq 0 ]; then echo "Tot correcte. Podeu fer push."; else echo "$errors problema(es). Arregleu-los abans de fer push."; exit 1; fi
