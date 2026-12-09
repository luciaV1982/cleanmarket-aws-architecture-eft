param(
 [ValidateSet('Check','Deploy','Validate','Destroy')][string]$Mode='Check',
 [ValidateRange(1,7)][int]$StartAt=1,
 [Parameter(Mandatory=$true)]
 [ValidatePattern('^[0-9]{12}$')]
 [string]$AccountId
)
$ErrorActionPreference='Stop'
$Infra=Split-Path -Parent $PSScriptRoot
$Root=Split-Path -Parent $Infra
$Tf=Join-Path $Infra 'terraform'
$App=Join-Path $Root '02_Codigo\desarrolloappEFT'
$Region='us-east-1'; $Account=$AccountId; $Context='cleanmarket-eft'; $Ns='cleanmarket'
$Names=@('get-products','create-product','update-product','delete-product')
$Workspace="lab-$Account"
$Private=Join-Path $Infra ".lab-private\$Account"
$Runtime=Join-Path $Private 'runtime.tfvars.json'
$Utf8=New-Object System.Text.UTF8Encoding($false)
function Run([string]$Exe,[string[]]$ArgList) {
 & $Exe @ArgList
 if($LASTEXITCODE -ne 0){throw "$Exe failed (exit $LASTEXITCODE)"}
}
function T { Run terraform (@("-chdir=$Tf")+@($args)) }
function A { Run aws (@($args)+@('--region',$Region,'--no-cli-pager')) }
function K { Run kubectl (@('--context',$Context)+@($args)) }
function OutTf([string]$Name){ $v=T output -raw $Name; return (($v -join "`n").Trim()) }
function ApplyText([string]$Body){
 $file=Join-Path $env:TEMP ('cleanmarket-manifest-'+[guid]::NewGuid().ToString('N')+'.yaml')
 try{[IO.File]::WriteAllText($file,$Body,$Utf8); K apply -f $file}finally{Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue}
}
# Collect all stdout lines before parsing JSON (Windows PowerShell 5.1).
function JsonText($Lines){return (ConvertFrom-Json -InputObject ($Lines -join "`n"))}
function AwsProbe([string[]]$Arguments){
 $ErrorActionPreference='Continue'
 $result=& aws @Arguments --region $Region --no-cli-pager 2>&1
 $code=$LASTEXITCODE
 return @{Code=$code;Text=($result -join "`n")}
}
function FrontendExists {
 $bucket="cleanmarket-frontend-$Account"
 $r=AwsProbe @('s3api','head-bucket','--bucket',$bucket,'--expected-bucket-owner',$Account)
 if($r.Code -eq 0){return $true}
 if($r.Text -match '\(404\).*HeadBucket'){
  $owned=JsonText (A s3api list-buckets --output json)
  if($bucket -notin @($owned.Buckets | ForEach-Object {$_.Name})){return $false}
  throw 'S3 HEAD 404 but bucket still listed; retry audit later.'
 }
 throw "S3 existence could not be verified: $($r.Text)"
}
function AssertAccount {
 $actual=(A sts get-caller-identity --query Account --output text).Trim()
 if($actual -cne $Account){throw 'AWS account mismatch. Stop.'}
 $env:TF_VAR_aws_account_id=$Account; $env:TF_VAR_region=$Region; $env:TF_VAR_project_name='cleanmarket'
}
function InitializeWorkspace {
 AssertAccount

 New-Item -ItemType Directory -Force $Private | Out-Null

 T init -input=false | Out-Host

 $workspaces=@(
  T workspace list | ForEach-Object {
   ($_ -replace '^\s*\*\s*','').Trim()
  }
 )

 if($Workspace -in $workspaces){
  T workspace select $Workspace | Out-Host
 }
 else {
  if($Mode -in @('Validate','Destroy') -or $StartAt -gt 1){
   throw 'Expected workspace does not exist. Stop.'
  }

  T workspace new $Workspace | Out-Host
 }

 $selected=((T workspace show) -join '').Trim()

 if($selected -cne $Workspace){
  throw 'Terraform workspace mismatch. Stop.'
 }

 Write-Host "AWS ACCOUNT: $Account" -ForegroundColor Green
 Write-Host "TERRAFORM WORKSPACE: $selected" -ForegroundColor Green
}
function AssertStateAccount {if((OutTf 'aws_account_id') -cne $Account){throw 'Terraform state account mismatch'}}
function Password {
 if(-not $env:TF_VAR_db_password){$s=Read-Host 'MySQL password (reuse original on resume)' -AsSecureString; $env:TF_VAR_db_password=[System.Net.NetworkCredential]::new('',$s).Password}
 if($env:TF_VAR_db_password.Length -lt 12){throw 'Use at least 12 characters'}
}
function Connect([string]$cluster='') {
 if(!$cluster){AssertStateAccount; $cluster=OutTf 'eks_cluster_name'}
 if($cluster -cne 'cleanmarket-cluster'){throw 'Unexpected cluster'}
 New-Item -ItemType Directory -Force $Private | Out-Null
 $env:KUBECONFIG=Join-Path $Private 'kubeconfig'
 A eks update-kubeconfig --name $cluster --alias $Context --kubeconfig $env:KUBECONFIG | Out-Host
}
function PlanApply([string]$Name,[switch]$Destroy){
 New-Item -ItemType Directory -Force $Private | Out-Null

 $p=Join-Path $Private "$Name.tfplan"
 $opts=@('plan','-input=false',"-out=$p")

 if(Test-Path $Runtime){
  $opts+= "-var-file=$Runtime"
 }

 if($Destroy){
  $opts+= '-destroy'
 }

 try {
  T @opts | Out-Host

  if((Read-Host 'Review plan. Type SI to apply') -cne 'SI'){
   throw 'Cancelled'
  }

  T apply -input=false $p | Out-Host
 }
 finally {
  if(Test-Path $p){
   Remove-Item -LiteralPath $p -Force
  }
 }
}
function EnsureFrontendBucket {
 $bucket="cleanmarket-frontend-$Account"
 if(!(FrontendExists)){A s3api create-bucket --bucket $bucket | Out-Null}
 A s3api head-bucket --bucket $bucket --expected-bucket-owner $Account
 A s3api put-bucket-website --bucket $bucket --expected-bucket-owner $Account --website-configuration 'IndexDocument={Suffix=index.html}'
 A s3api put-public-access-block --bucket $bucket --expected-bucket-owner $Account --public-access-block-configuration 'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=false,RestrictPublicBuckets=false'
 $policy=@{Version='2012-10-17';Statement=@(@{Sid='PublicReadFrontend';Effect='Allow';Principal='*';Action='s3:GetObject';Resource=@('index.html','css/styles.css','js/app.js','js/config.js'|ForEach-Object{"arn:aws:s3:::$bucket/$_"})})}
 $file=Join-Path $env:TEMP ('cleanmarket-policy-'+[guid]::NewGuid().ToString('N')+'.json')
 try{[IO.File]::WriteAllText($file,(ConvertTo-Json -InputObject $policy -Depth 8),$Utf8); A s3api put-bucket-policy --bucket $bucket --expected-bucket-owner $Account --policy "file://$file"}finally{Remove-Item $file -Force -ErrorAction SilentlyContinue}
}
function RemoveFrontendBucket {
 $bucket="cleanmarket-frontend-$Account"
 if(FrontendExists){
  $version=JsonText (A s3api get-bucket-versioning --bucket $bucket --expected-bucket-owner $Account --output json)
  if($version.Status -in @('Enabled','Suspended')){throw 'Versioned bucket: inspect object versions before deleting.'}
  A s3 rb "s3://$bucket" --force | Out-Host
 }
 $absent=$false
 for($i=0;$i -lt 12;$i++){
  try{if(!(FrontendExists)){$absent=$true;break}}catch{Write-Warning $_.Exception.Message}
  Start-Sleep 5
 }
 if(!$absent){throw 'Frontend absence not verified'}
 Write-Host 'Frontend bucket absent (HEAD 404 and not listed).'
}
# Never ignore an unrecognized resource or a permission failure.
function TestDeletedTag([string]$Arn){
 if($Arn -ceq "arn:aws:s3:::cleanmarket-frontend-$Account"){return (!(FrontendExists))}
 if($Arn -match '^arn:aws:ec2:[^:]+:[^:]+:security-group-rule/(sgr-[a-f0-9]+)$'){
  $r=AwsProbe @('ec2','describe-security-group-rules','--security-group-rule-ids',$Matches[1])
  return ($r.Code -ne 0 -and $r.Text -match 'InvalidSecurityGroupRuleId.NotFound')
 }
 if($Arn -match '^arn:aws:ec2:[^:]+:[^:]+:vpc-endpoint/(vpce-[a-f0-9]+)$'){
  $r=AwsProbe @('ec2','describe-vpc-endpoints','--vpc-endpoint-ids',$Matches[1])
  return ($r.Code -ne 0 -and $r.Text -match 'InvalidVpcEndpointId.NotFound')
 }
 if($Arn -match '^arn:aws:ec2:[^:]+:[^:]+:natgateway/(nat-[a-f0-9]+)$'){
  $r=AwsProbe @('ec2','describe-nat-gateways','--nat-gateway-ids',$Matches[1],'--query','NatGateways[].State','--output','text')
  return (($r.Code -eq 0 -and $r.Text.Trim() -eq 'deleted') -or ($r.Code -ne 0 -and $r.Text -match 'NatGatewayNotFound'))
 }
 return $false
}
function AuditTags {
 $remaining=@()
 for($i=0;$i -lt 4;$i++){
  $tagged=JsonText (A resourcegroupstaggingapi get-resources --tag-filters 'Key=Project,Values=cleanmarket' --output json)
  $remaining=@(foreach($entry in $tagged.ResourceTagMappingList){if($entry.ResourceARN -and !(TestDeletedTag $entry.ResourceARN)){$entry.ResourceARN}})
  if($remaining.Count -eq 0){Write-Host 'Tagged resource audit clear (including direct checks of stale references). Check untagged resources and billing separately.' -ForegroundColor Green;return}
  if($i -lt 3){Start-Sleep 10}
 }
 $remaining|Out-Host;throw 'Tagged resources remain or could not be verified; inspect AWS'
}
function WaitHttp([string]$Url){
 for($i=0;$i -lt 60;$i++){try{ $r=Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 10; if($r.StatusCode -eq 200){return}}catch{}; Start-Sleep 10}; throw "HTTP unavailable: $Url"
}
function Render([string]$File){
 $txt=Get-Content (Join-Path $App "k8s\$File") -Raw
 $txt=$txt.Replace('<ACCOUNT_ID>',$Account).Replace('<RDS_ENDPOINT>',(OutTf 'rds_endpoint'))
 if($File -eq 'init-db-job.yaml'){$txt=$txt -replace '(?m)^(\s*backoffLimit:)\s*2\s*$', '$1 0'}
 ApplyText $txt
}
function CheckLocal {
 # M61 - Validate portable manifests
 $configPath = Join-Path $App 'k8s\configmap.yaml'
 $configText = Get-Content -LiteralPath $configPath -Raw

 if ($configText -notmatch '(?m)^\s*DB_HOST:\s*["'']?<RDS_ENDPOINT>["'']?\s*$') {
     throw 'M61: configmap.yaml must use <RDS_ENDPOINT> for DB_HOST'
 }

 foreach ($n in $Names) {
     $manifestPath = Join-Path $App "k8s\$n-deployment.yaml"
     $manifestText = Get-Content -LiteralPath $manifestPath -Raw

     $expectedImage = "<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/cleanmarket-${n}:latest"

     $imagePattern = '(?m)^\s*image:\s*["'']?' + [regex]::Escape($expectedImage) + '["'']?\s*$'

     if ($manifestText -notmatch $imagePattern) {
         throw "M61: Invalid ECR image template in $n-deployment.yaml"
     }
 }

 Write-Host 'M61 OK: RDS and ECR templates are portable' -ForegroundColor Green
 foreach($tool in @('terraform','aws','kubectl','docker','python','node','npm.cmd')){if(-not(Get-Command $tool -ErrorAction SilentlyContinue)){throw "Missing tool: $tool"}}
 foreach($f in @('namespace','configmap','init-db-job','ingressclass','ingress','hpa')+@($Names|ForEach-Object{"$_-deployment"})){if(!(Test-Path (Join-Path $App "k8s\$f.yaml"))){throw "Missing manifest: $f"}}
 foreach($f in @('init.sql','tests\e2e.py','S3Frontend\js\config.js','S3Frontend\index.html')){if(!(Test-Path (Join-Path $App $f))){throw "Missing: $f"}}
 foreach($n in $Names){if(!(Test-Path (Join-Path $App "microserviciosEKSBackend\$n\Dockerfile"))){throw "Missing Dockerfile: $n"}}
 foreach($n in @('procesar-carrito','crear-orden','procesar-orden')){if(!(Test-Path (Join-Path $Infra "lambda-packages\$n.zip"))){throw "Missing ZIP: $n"}}
 T validate
 Write-Host 'LOCAL CHECK OK (no AWS changes)' -ForegroundColor Green
}
$OldKube=$env:KUBECONFIG
$OldWorkspace=$env:TF_WORKSPACE

try {
 if($env:TF_WORKSPACE){
  throw 'TF_WORKSPACE environment variable is set. Clear it before continuing.'
 }

 InitializeWorkspace

 if($Mode -eq 'Check'){
  CheckLocal
  return
 }
 if($Mode -eq 'Deploy'){
  Write-Host 'SNS: confirm the email when AWS sends the subscription request during deployment.'
  CheckLocal; if((Get-Content (Join-Path $Tf 's3.tf') -Raw) -match 'resource\s+"aws_s3_bucket"'){throw 'Run S3 migration first'}; Password
  if($StartAt -le 1){
 $statePath=Join-Path $Tf "terraform.tfstate.d\$Workspace\terraform.tfstate"

 if(Test-Path -LiteralPath $statePath){
  $existingState=@(T state list | Where-Object {
   $_ -notmatch '^data\.'
  })

  if($existingState.Count -gt 0){
   AssertStateAccount
  }
 }
 else {
  Write-Host 'New workspace: no previous Terraform state.' -ForegroundColor Cyan
 }

 if(Test-Path $Runtime){throw 'Phase 2 settings exist. Review state and resume.'}

 if(Test-Path $Runtime){throw 'Phase 2 settings exist. Review state and resume.'}
   Run docker @('info','--format','{{.ServerVersion}}')
   & (Join-Path $PSScriptRoot 'package-lambdas.ps1')
   T init -input=false
   PlanApply 'cleanmarket-phase1'
  }
  AssertStateAccount
  if($StartAt -le 2){
   Write-Host '2/7 ECR images'
   $registry="$Account.dkr.ecr.$Region.amazonaws.com"
   $dc=Join-Path $env:TEMP ('cleanmarket-docker-'+[guid]::NewGuid().ToString('N'))
   New-Item -ItemType Directory $dc | Out-Null
   try {
    $token=((A ecr get-login-password) -join '').Trim()
    if([string]::IsNullOrWhiteSpace($token)){throw 'Empty ECR token'}
    $auth=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("AWS:$token"))
    $dockerConfig=@{auths=@{$registry=@{auth=$auth}}}
    [IO.File]::WriteAllText((Join-Path $dc 'config.json'),(ConvertTo-Json -InputObject $dockerConfig -Depth 5 -Compress),$Utf8)
    Write-Host 'ECR temporary authentication prepared' 
    foreach($n in $Names){$url=OutTf ('ecr_'+$n.Replace('-','_')+'_url'); $tag="${url}:latest"; Run docker @('build','--platform','linux/amd64','-t',$tag,(Join-Path $App "microserviciosEKSBackend\$n")); Run docker @('--config',$dc,'push',$tag)}
   }finally{Remove-Item $dc -Recurse -Force; Remove-Variable token,auth,dockerConfig -ErrorAction SilentlyContinue}
  }
  Connect
  if($StartAt -le 3){Write-Host '3/7 EKS'; K get nodes; K wait --for=condition=Ready nodes --all --timeout=600s; K rollout status deployment/metrics-server -n kube-system --timeout=300s}
  if($StartAt -le 4){
   Write-Host '4/7 MySQL'
   Render 'namespace.yaml'; Render 'configmap.yaml'
   # ASCII JSON with base64 data: no password in command arguments or temporary file.
   $encoded=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($env:TF_VAR_db_password))
   $secretJson='{"apiVersion":"v1","kind":"Secret","metadata":{"name":"cleanmarket-secret","namespace":"'+$Ns+'"},"type":"Opaque","data":{"DB_USER":"YWx1bW5v","DB_PASS":"'+$encoded+'"}}'
   try{
    $secretJson | kubectl --context $Context apply --server-side -f -
    if($LASTEXITCODE -ne 0){throw 'Secret failed'}
   }finally{Remove-Variable secretJson,encoded -ErrorAction SilentlyContinue}
   $jobs=JsonText (K get jobs -n $Ns -o json)
   $existing=$jobs.items | Where-Object {$_.metadata.name -eq 'init-db'}
   if($existing){if($existing.status.succeeded -ge 1){Write-Host 'Existing successful init-db preserved'}else{throw 'Existing incomplete init-db: inspect logs and SQL before retry; seeds are not idempotent'}}
   else{
      $sqlPath = Join-Path $App 'init.sql'

    if (!(Test-Path $sqlPath)) {
        throw 'init.sql not found'
    }

    $sqlYaml = kubectl --context $Context create configmap cleanmarket-init-sql -n $Ns "--from-file=init.sql=$sqlPath" --dry-run=client -o yaml

    if ($LASTEXITCODE -ne 0) {
        throw 'SQL ConfigMap generation failed'
    }

    $sqlYaml | kubectl --context $Context apply -f -

    if ($LASTEXITCODE -ne 0) {
        throw 'SQL ConfigMap apply failed'
    }

    Render 'init-db-job.yaml'
    K wait --for=condition=complete job/init-db -n $Ns --timeout=600s
    K logs job/init-db -n $Ns
   }
  }
  if($StartAt -le 5){
   Write-Host '5/7 Kubernetes'
   foreach($n in $Names){Render "$n-deployment.yaml"; K rollout status "deployment/$n" -n $Ns --timeout=600s}
   Render 'hpa.yaml'; Render 'ingressclass.yaml'; Render 'ingress.yaml'; K get 'pods,svc,hpa,ingress' -n $Ns
  }
  if($StartAt -le 6){
   Write-Host '6/7 API and SQS'
   $dns=''; for($i=0;$i -lt 60;$i++){$dns=(K get ingress cleanmarket-ingress -n $Ns -o 'jsonpath={.status.loadBalancer.ingress[0].hostname}') -join ''; if($dns){break}; Start-Sleep 10}
   if(!$dns){throw 'ALB DNS not available'}; WaitHttp "http://$dns/api/products"
   [IO.File]::WriteAllText($Runtime,(@{alb_dns_name=$dns;enable_order_processing=$true}|ConvertTo-Json),$Utf8)
   PlanApply 'cleanmarket-phase2'
   WaitHttp ((OutTf 'api_gateway_url')+'/api/products')
  }
  if($StartAt -le 7){
   Write-Host '7/7 Frontend'
   EnsureFrontendBucket
   $bucket=OutTf 'frontend_bucket_name'; if($bucket -cne "cleanmarket-frontend-$Account"){throw 'Unexpected bucket'}
   $api=OutTf 'api_gateway_url'; $web=Join-Path $App 'S3Frontend'
   $tmp=Join-Path $env:TEMP ('cleanmarket-config-'+[guid]::NewGuid().ToString('N')+'.js')
   try {
    [IO.File]::WriteAllText($tmp,('window.CLEANMARKET_CONFIG = '+(@{apiBase=$api;productsBase=$api;serverlessEnabled=$true}|ConvertTo-Json -Compress)+';'),$Utf8)
    foreach($f in @('index.html','css/styles.css','js/app.js')){A s3 cp (Join-Path $web $f) "s3://$bucket/$f" --cache-control no-cache}
    A s3 cp $tmp "s3://$bucket/js/config.js" --content-type application/javascript --cache-control no-cache
    WaitHttp (OutTf 'frontend_website_url')
   }finally{if(Test-Path $tmp){Remove-Item $tmp -Force}}
  }
  Write-Host 'Deployment stages complete. Run Validate.' -ForegroundColor Green
 }
 elseif($Mode -eq 'Validate'){
  Connect; WaitHttp (OutTf 'frontend_website_url'); K get nodes; K get 'pods,deploy,svc,hpa,ingress' -n $Ns; K top pods -n $Ns
  $ev=Join-Path $Root '04_Evidencias'; New-Item -ItemType Directory -Force $ev|Out-Null
  $result=Join-Path $ev ('E2E_'+(Get-Date -Format 'yyyyMMdd_HHmmss')+'.json')
  Run python @((Join-Path $App 'tests\e2e.py'),(OutTf 'api_gateway_url'),'--output',$result)
  Write-Host "E2E evidence: $result"
 }
 elseif($Mode -eq 'Destroy'){
  Write-Warning 'Deletes CleanMarket data and infrastructure in the selected state. Back up needed evidence first.'
  if((Read-Host 'Type ELIMINAR-CLEANMARKET') -cne 'ELIMINAR-CLEANMARKET'){return}
  Password; T init -input=false
  $state=@(T state list)
  if(@($state|Where-Object{$_ -notmatch '^data\.'}).Count -eq 0){RemoveFrontendBucket; if(Test-Path $Runtime){Remove-Item $Runtime -Force}; AuditTags; return}
  AssertStateAccount

# Read only identifiers from state, never print or persist state JSON.
$snapshot=JsonText (T state pull)
  function StateId([string]$Type,[string]$Name){
   $r=@($snapshot.resources | Where-Object {$_.mode -eq 'managed' -and $_.type -eq $Type -and $_.name -eq $Name})
   if($r.Count -eq 1){return $r[0].instances[0].attributes.id}
  }
  $vpc=StateId 'aws_vpc' 'main'
  $cluster=StateId 'aws_eks_cluster' 'main'
  $uuid=StateId 'aws_lambda_event_source_mapping' 'orders'
  Remove-Variable snapshot
  if($uuid){
   A lambda update-event-source-mapping --uuid $uuid --no-enabled | Out-Null
   $disabled=$false; for($i=0;$i -lt 60;$i++){if((A lambda get-event-source-mapping --uuid $uuid --query State --output text) -eq 'Disabled'){$disabled=$true;break};Start-Sleep 5};if(!$disabled){throw 'SQS mapping still active'}
  }
  if($cluster){
   if($cluster -cne 'cleanmarket-cluster'){throw 'Unexpected cluster in state'}
   $status=A eks describe-cluster --name $cluster --query 'cluster.status' --output text
   if($status -eq 'ACTIVE'){
    Connect $cluster
    $namespaces=JsonText (K get namespaces -o json)
    if($Ns -in @($namespaces.items | ForEach-Object {$_.metadata.name})){
     K delete ingress cleanmarket-ingress -n $Ns --ignore-not-found=true --wait=true --timeout=600s
     K delete namespace $Ns --ignore-not-found=true --wait=true --timeout=600s
    }
   } elseif($status -notin @('FAILED','CREATING','DELETING')){throw "Cluster status needs review: $status"}
  }
  if($vpc){
   $clear=$false
   for($i=0;$i -lt 60;$i++){
    $lbs=JsonText (A elbv2 describe-load-balancers --output json)
    if(@($lbs.LoadBalancers|Where-Object{$_.VpcId -eq $vpc}).Count -eq 0){$clear=$true;break}
    Start-Sleep 10
   }
   if(!$clear){throw 'Residual load balancer in VPC; inspect before Terraform destroy'}
  }
  PlanApply 'cleanmarket-destroy' -Destroy
  RemoveFrontendBucket
  $left=@(T state list | Where-Object{$_ -notmatch '^data\.'})
  if($left.Count -gt 0){$left|Out-Host;throw 'Managed state resources remain'}
  if(Test-Path $Runtime){Remove-Item $Runtime -Force}
  Write-Host 'Terraform managed state empty.' -ForegroundColor Green
  AuditTags
 }
}finally{
 $env:KUBECONFIG=$OldKube
 $env:TF_WORKSPACE=$OldWorkspace

 Remove-Item Env:TF_VAR_db_password -ErrorAction SilentlyContinue
 Remove-Item Env:TF_VAR_aws_account_id -ErrorAction SilentlyContinue
 Remove-Item Env:TF_VAR_region -ErrorAction SilentlyContinue
 Remove-Item Env:TF_VAR_project_name -ErrorAction SilentlyContinue
}

