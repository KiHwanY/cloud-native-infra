$ErrorActionPreference = "Stop"

$sourceImage = "sonarqube:26.7.0.124771-community"
$targetImage = "harbor.local/library/sonarqube/sonarqube:26.7.0.124771-community"

docker login harbor.local
docker pull $sourceImage
docker tag $sourceImage $targetImage
docker push $targetImage

Write-Host "Mirrored $targetImage"

