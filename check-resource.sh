echo "Check region ap-southeast-2..."
aws resourcegroupstaggingapi get-resources --region ap-southeast-2

echo "Check EC2 ..."
aws ec2 describe-instances --query "Reservations[*].Instances[*].{ID:InstanceId,State:State.Name,Type:InstanceType}" --output table

echo "Check EBS..."
aws ec2 describe-volumes --query "Volumes[*].{ID:VolumeId,Size:Size,State:State}" --output table

echo "Check Elastic IP..."
aws ec2 describe-volumes --query "Volumes[*].{ID:VolumeId,Size:Size,State:State}" --output table

echo "Check NAT..."
aws ec2 describe-nat-gateways --query "NatGateways[*].{ID:NatGatewayId,State:State,Vpc:VpcId}" --output table

echo "Check RDS..."
aws rds describe-db-instances --query "DBInstances[*].{ID:DBInstanceIdentifier,Status:DBInstanceStatus}" --output table

echo "DONE"
