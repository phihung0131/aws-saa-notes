# Bộ Lab AWS EC2 – Từ Cơ Bản Đến Chuyên Sâu

> Yêu cầu chung: đã cài `aws cli v2`, đã `aws configure`, có VPC + Subnet sẵn (dùng VPC mặc định hoặc lấy `VPC_ID`/`SUBNET_ID` từ bộ lab VPC trước).
> Region ví dụ: `ap-southeast-1`. Instance type ví dụ dùng `t3.micro` (free tier eligible ở nhiều account).
> **Luôn terminate/xóa tài nguyên sau lab** — đặc biệt EBS volume rời, Elastic IP không gắn, NAT/ASG đều tính phí.

---

## Lab 1 – Launch EC2 instance cơ bản

**Mục tiêu:** Làm quen vòng đời EC2: chọn AMI, instance type, key pair, security group, launch, SSH vào, terminate.

### Console
1. **EC2 Console → Launch Instance**.
2. Name: `lab1-instance`. AMI: Amazon Linux 2023.
3. Instance type: `t3.micro`.
4. Key pair: Create new key pair → `lab1-key` (.pem), tải về máy, `chmod 400 lab1-key.pem`.
5. Network settings: chọn VPC/Subnet có sẵn, Auto-assign public IP = Enable.
6. Security group: Create new, allow SSH (22) từ "My IP".
7. Storage: giữ mặc định 8GB gp3.
8. Launch Instance → đợi status check "2/2 checks passed".
9. SSH: `ssh -i lab1-key.pem ec2-user@<PUBLIC_IP>`.
10. Xong thì **Instance State → Terminate**.

### CLI
```bash
# Tạo key pair
aws ec2 create-key-pair --key-name lab1-key --query 'KeyMaterial' --output text > lab1-key.pem
chmod 400 lab1-key.pem

# Tìm AMI Amazon Linux 2023 mới nhất
AMI_ID=$(aws ec2 describe-images --owners amazon \
  --filters "Name=name,Values=al2023-ami-*-x86_64" "Name=state,Values=available" \
  --query 'sort_by(Images,&CreationDate)[-1].ImageId' --output text)

# Security group
SG_ID=$(aws ec2 create-security-group --group-name lab1-sg --description "lab1" \
  --vpc-id $VPC_ID --query 'GroupId' --output text)
aws ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 22 --cidr $(curl -s ifconfig.me)/32

# Launch instance
INSTANCE_ID=$(aws ec2 run-instances --image-id $AMI_ID --instance-type t3.micro \
  --key-name lab1-key --security-group-ids $SG_ID --subnet-id $SUBNET_ID \
  --associate-public-ip-address \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=lab1-instance}]' \
  --query 'Instances[0].InstanceId' --output text)

aws ec2 wait instance-running --instance-ids $INSTANCE_ID
PUBLIC_IP=$(aws ec2 describe-instances --instance-ids $INSTANCE_ID \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
echo "SSH: ssh -i lab1-key.pem ec2-user@$PUBLIC_IP"
```

**Dọn dẹp:**
```bash
aws ec2 terminate-instances --instance-ids $INSTANCE_ID
aws ec2 wait instance-terminated --instance-ids $INSTANCE_ID
aws ec2 delete-security-group --group-id $SG_ID
aws ec2 delete-key-pair --key-name lab1-key
```

---

## Lab 2 – EBS Volumes: attach, resize, snapshot

**Mục tiêu:** Hiểu vòng đời EBS: tạo volume rời, attach vào instance, format/mount, tạo snapshot, resize volume, restore từ snapshot.

### Console
1. Từ instance ở Lab 1 (hoặc tạo mới), vào **EC2 → Volumes → Create Volume**: 10GB gp3, cùng AZ với instance.
2. Chọn volume vừa tạo → **Actions → Attach Volume** → chọn instance, device `/dev/sdf`.
3. SSH vào instance, format và mount:
   ```bash
   sudo mkfs -t xfs /dev/xvdf
   sudo mkdir /data && sudo mount /dev/xvdf /data
   ```
4. Ghi vài file test vào `/data`.
5. **Volumes → chọn volume → Actions → Create Snapshot**.
6. Sau khi snapshot Complete, thử **modify volume**: Actions → Modify Volume → tăng size lên 20GB.
7. Trong instance, mở rộng filesystem: `sudo growpart /dev/xvdf 1 && sudo xfs_growfs /data` (tùy loại FS).
8. Từ snapshot, **Actions → Create volume from snapshot** để tạo volume mới ở AZ khác — minh họa cách backup/restore cross-AZ.

### CLI
```bash
AZ=$(aws ec2 describe-instances --instance-ids $INSTANCE_ID \
  --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' --output text)

VOL_ID=$(aws ec2 create-volume --availability-zone $AZ --size 10 --volume-type gp3 \
  --tag-specifications 'ResourceType=volume,Tags=[{Key=Name,Value=lab2-vol}]' \
  --query 'VolumeId' --output text)

aws ec2 wait volume-available --volume-ids $VOL_ID
aws ec2 attach-volume --volume-id $VOL_ID --instance-id $INSTANCE_ID --device /dev/sdf

# (SSH vào instance để format/mount như hướng dẫn Console ở trên)

# Tạo snapshot
SNAP_ID=$(aws ec2 create-snapshot --volume-id $VOL_ID \
  --description "lab2-snapshot" --query 'SnapshotId' --output text)
aws ec2 wait snapshot-completed --snapshot-ids $SNAP_ID

# Resize volume lên 20GB
aws ec2 modify-volume --volume-id $VOL_ID --size 20

# Tạo volume mới từ snapshot (vd ở AZ khác để test khôi phục)
NEW_VOL_ID=$(aws ec2 create-volume --availability-zone ap-southeast-1b \
  --snapshot-id $SNAP_ID --volume-type gp3 --query 'VolumeId' --output text)
```

**Dọn dẹp:**
```bash
aws ec2 detach-volume --volume-id $VOL_ID
aws ec2 delete-volume --volume-id $VOL_ID
aws ec2 delete-volume --volume-id $NEW_VOL_ID
aws ec2 delete-snapshot --snapshot-id $SNAP_ID
```

---

## Lab 3 – Elastic IP & Instance Metadata Service (IMDSv2)

**Mục tiêu:** Gán IP tĩnh cho instance; truy vấn metadata service để lấy thông tin instance (thường dùng trong script tự động hóa); hiểu vì sao nên bắt buộc IMDSv2 (bảo mật, chống SSRF).

### Console
1. **EC2 → Elastic IPs → Allocate Elastic IP address**.
2. **Actions → Associate Elastic IP address** → chọn instance ở Lab 1.
3. Ghi chú: instance dừng/khởi động lại vẫn giữ IP này (khác với public IP mặc định sẽ đổi mỗi lần restart).
4. SSH vào instance, thử truy vấn metadata:
   ```bash
   TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" \
     -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
   curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id
   ```
5. Vào **Instance settings → Modify instance metadata options** → set **IMDSv2 = Required** (tắt IMDSv1) để chặn truy cập metadata không token — best practice bảo mật.
6. Khi xong, **Disassociate** rồi **Release** Elastic IP (IP không gắn instance sẽ bị tính phí).

### CLI
```bash
ALLOC_ID=$(aws ec2 allocate-address --domain vpc --query 'AllocationId' --output text)
aws ec2 associate-address --instance-id $INSTANCE_ID --allocation-id $ALLOC_ID

# Bắt buộc IMDSv2
aws ec2 modify-instance-metadata-options --instance-id $INSTANCE_ID \
  --http-tokens required --http-endpoint enabled
```

**Dọn dẹp:**
```bash
ASSOC_ID=$(aws ec2 describe-addresses --allocation-ids $ALLOC_ID --query 'Addresses[0].AssociationId' --output text)
aws ec2 disassociate-address --association-id $ASSOC_ID
aws ec2 release-address --allocation-id $ALLOC_ID
```

---

## Lab 4 – User Data: bootstrap tự động khi khởi tạo

**Mục tiêu:** Dùng User Data script để tự động cài đặt/cấu hình instance ngay khi launch (vd cài web server) mà không cần SSH thủ công.

### Console
1. **Launch Instance** như Lab 1, nhưng ở phần **Advanced details → User data**, dán:
   ```bash
   #!/bin/bash
   dnf update -y
   dnf install -y httpd
   systemctl enable --now httpd
   echo "<h1>Hello from $(hostname -f)</h1>" > /var/www/html/index.html
   ```
2. Mở port 80 trong Security Group.
3. Sau khi instance running, truy cập `http://<PUBLIC_IP>` bằng trình duyệt → thấy trang web đã tự cài sẵn.
4. SSH vào kiểm tra log bootstrap: `cat /var/log/cloud-init-output.log`.

### CLI
```bash
cat > user-data.sh << 'EOF'
#!/bin/bash
dnf update -y
dnf install -y httpd
systemctl enable --now httpd
echo "<h1>Hello from $(hostname -f)</h1>" > /var/www/html/index.html
EOF

aws ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 80 --cidr 0.0.0.0/0

INSTANCE_ID=$(aws ec2 run-instances --image-id $AMI_ID --instance-type t3.micro \
  --key-name lab1-key --security-group-ids $SG_ID --subnet-id $SUBNET_ID \
  --associate-public-ip-address \
  --user-data file://user-data.sh \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=lab4-instance}]' \
  --query 'Instances[0].InstanceId' --output text)
```

---

## Lab 5 – Custom AMI & Launch Template

**Mục tiêu:** "Đóng gói" 1 instance đã cấu hình sẵn thành AMI để tái sử dụng, sau đó tạo Launch Template chuẩn hóa cấu hình launch (dùng lại cho Auto Scaling ở Lab 6).

### Console
1. Từ instance Lab 4 (đã có web server), **Actions → Image and templates → Create image**.
2. Đặt tên `lab5-webserver-ami`, No reboot = để mặc định (sẽ reboot để đảm bảo consistency).
3. Đợi AMI ở trạng thái **Available** (Images → AMIs).
4. **EC2 → Launch Templates → Create launch template**: tên `lab5-lt`, AMI = chọn AMI vừa tạo, instance type `t3.micro`, key pair, security group (mở port 80).
5. Test: **Launch instance from template** → xác nhận instance mới có sẵn web server ngay lập tức, không cần user-data.

### CLI
```bash
AMI_NEW=$(aws ec2 create-image --instance-id $INSTANCE_ID \
  --name "lab5-webserver-ami" --query 'ImageId' --output text)
aws ec2 wait image-available --image-ids $AMI_NEW

aws ec2 create-launch-template --launch-template-name lab5-lt \
  --launch-template-data "{
    \"ImageId\":\"$AMI_NEW\",
    \"InstanceType\":\"t3.micro\",
    \"KeyName\":\"lab1-key\",
    \"SecurityGroupIds\":[\"$SG_ID\"]
  }"

# Launch từ template
aws ec2 run-instances --launch-template LaunchTemplateName=lab5-lt,Version='$Latest' \
  --subnet-id $SUBNET_ID --associate-public-ip-address
```

---

## Lab 6 – Auto Scaling Group + scaling policy

**Mục tiêu:** Tự động scale số lượng instance theo tải (CPU), tự phục hồi khi instance chết.

### Console
1. **EC2 → Auto Scaling Groups → Create Auto Scaling group**: tên `lab6-asg`, chọn Launch Template `lab5-lt`.
2. Network: chọn VPC, 2 subnet (khác AZ) để có HA.
3. Group size: Desired = 2, Min = 1, Max = 4.
4. **Scaling policies**: chọn Target tracking, metric = Average CPU Utilization, target value = 50%.
5. Tạo xong → vào **Activity** tab xem log ASG launch 2 instance đầu tiên.
6. Test tự phục hồi: vào EC2, terminate thủ công 1 instance thuộc ASG → quan sát ASG tự launch instance mới thay thế (mất ~1-2 phút).
7. Test scale-out: SSH vào 1 instance, chạy `stress-ng --cpu 2 --timeout 300s` (cần cài `stress-ng`) để đẩy CPU cao → theo dõi CloudWatch alarm trigger, ASG launch thêm instance.

### CLI
```bash
aws autoscaling create-auto-scaling-group \
  --auto-scaling-group-name lab6-asg \
  --launch-template LaunchTemplateName=lab5-lt,Version='$Latest' \
  --min-size 1 --max-size 4 --desired-capacity 2 \
  --vpc-zone-identifier "$SUBNET_ID_A,$SUBNET_ID_B"

aws autoscaling put-scaling-policy \
  --auto-scaling-group-name lab6-asg \
  --policy-name cpu-target-tracking \
  --policy-type TargetTrackingScaling \
  --target-tracking-configuration '{
    "PredefinedMetricSpecification": {"PredefinedMetricType": "ASGAverageCPUUtilization"},
    "TargetValue": 50.0
  }'
```

**Dọn dẹp:**
```bash
aws autoscaling update-auto-scaling-group --auto-scaling-group-name lab6-asg --min-size 0 --desired-capacity 0
aws autoscaling delete-auto-scaling-group --auto-scaling-group-name lab6-asg --force-delete
```

---

## Lab 7 – Application Load Balancer trước Auto Scaling Group

**Mục tiêu:** Phân phối traffic đến nhiều instance qua ALB, health check tự động loại instance lỗi.

### Console
1. **EC2 → Target Groups → Create target group**: type Instances, protocol HTTP:80, VPC tương ứng, health check path `/`.
2. **EC2 → Load Balancers → Create Load Balancer → Application Load Balancer**: tên `lab7-alb`, scheme Internet-facing, chọn ≥2 subnet ở 2 AZ khác nhau, security group mở port 80.
3. Listener HTTP:80 → forward đến target group vừa tạo.
4. Quay lại ASG Lab 6 → **Edit → Load balancing → Attach to an existing load balancer** → chọn target group này.
5. Truy cập DNS name của ALB (vd `lab7-alb-xxxx.ap-southeast-1.elb.amazonaws.com`) nhiều lần, quan sát response đổi giữa các instance (nếu trang có in hostname) → xác nhận load balancing hoạt động.
6. Tắt 1 instance → ALB tự động ngừng gửi traffic đến nó sau khi health check fail (mặc định vài chục giây).

### CLI
```bash
TG_ARN=$(aws elbv2 create-target-group --name lab7-tg --protocol HTTP --port 80 \
  --vpc-id $VPC_ID --health-check-path / --target-type instance \
  --query 'TargetGroups[0].TargetGroupArn' --output text)

ALB_ARN=$(aws elbv2 create-load-balancer --name lab7-alb --type application \
  --subnets $SUBNET_ID_A $SUBNET_ID_B --security-groups $SG_ID \
  --query 'LoadBalancers[0].LoadBalancerArn' --output text)

aws elbv2 create-listener --load-balancer-arn $ALB_ARN --protocol HTTP --port 80 \
  --default-actions Type=forward,TargetGroupArn=$TG_ARN

# Gắn target group vào ASG có sẵn
aws autoscaling attach-load-balancer-target-groups \
  --auto-scaling-group-name lab6-asg --target-group-arns $TG_ARN

aws elbv2 describe-load-balancers --load-balancer-arns $ALB_ARN \
  --query 'LoadBalancers[0].DNSName' --output text
```

---

## Lab 8 – IAM Role cho EC2 (least privilege, không hardcode access key)

**Mục tiêu:** Gán quyền cho instance truy cập S3 (hoặc dịch vụ khác) thông qua **Instance Profile** thay vì nhúng access key/secret vào code — best practice bảo mật bắt buộc.

### Console
1. **IAM → Roles → Create role**: Trusted entity = AWS service → EC2.
2. Attach policy `AmazonS3ReadOnlyAccess` (hoặc tạo custom policy scope hẹp hơn, vd chỉ 1 bucket cụ thể).
3. Tên role: `lab8-ec2-s3-role`.
4. Vào EC2 instance → **Actions → Security → Modify IAM role** → gán `lab8-ec2-s3-role`.
5. SSH vào instance, chạy `aws s3 ls` → thấy list bucket thành công **mà không cần `aws configure`** — chứng minh credentials được cấp tự động qua metadata service.
6. Thử `aws s3 cp somefile.txt s3://bucket/` (nếu chỉ có ReadOnly policy) → sẽ bị AccessDenied, minh họa nguyên tắc least privilege.

### CLI
```bash
# Trust policy cho phép EC2 assume role
cat > trust-policy.json << 'EOF'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"Service": "ec2.amazonaws.com"},
    "Action": "sts:AssumeRole"
  }]
}
EOF

aws iam create-role --role-name lab8-ec2-s3-role --assume-role-policy-document file://trust-policy.json
aws iam attach-role-policy --role-name lab8-ec2-s3-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess

aws iam create-instance-profile --instance-profile-name lab8-ec2-s3-profile
aws iam add-role-to-instance-profile --instance-profile-name lab8-ec2-s3-profile \
  --role-name lab8-ec2-s3-role

aws ec2 associate-iam-instance-profile --instance-id $INSTANCE_ID \
  --iam-instance-profile Name=lab8-ec2-s3-profile
```

---

## Lab 9 – Systems Manager: Session Manager & Run Command (quản lý không cần SSH/mở port 22)

**Mục tiêu:** Truy cập shell và chạy lệnh hàng loạt trên nhiều instance mà **không mở port 22**, không cần key pair — giảm bề mặt tấn công.

### Console
1. Đảm bảo instance có IAM Role với policy `AmazonSSMManagedInstanceCore` (tạo tương tự Lab 8).
2. Instance cần SSM Agent (Amazon Linux 2023 có sẵn) và route ra internet hoặc VPC Endpoint SSM (xem Lab VPC #5).
3. **Systems Manager → Session Manager → Start session** → chọn instance → mở được shell ngay trên browser, không cần SSH key.
4. **Systems Manager → Run Command → Run a command**: chọn document `AWS-RunShellScript`, nhập lệnh vd `df -h`, chọn target theo tag hoặc instance ID → chạy đồng loạt trên nhiều instance, xem output trực tiếp trong Console.
5. Thử **Patch Manager** (tùy chọn nâng cao): tạo Patch Baseline, chạy `AWS-RunPatchBaseline` để tự động vá lỗi hệ điều hành hàng loạt.

### CLI
```bash
# Gắn policy SSM vào role đã tạo ở Lab 8
aws iam attach-role-policy --role-name lab8-ec2-s3-role \
  --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore

# Bắt đầu session (cần cài Session Manager plugin cho CLI)
aws ssm start-session --target $INSTANCE_ID

# Run command hàng loạt theo tag
aws ssm send-command \
  --document-name "AWS-RunShellScript" \
  --targets "Key=tag:Name,Values=lab6-asg" \
  --parameters 'commands=["df -h", "uptime"]' \
  --query 'Command.CommandId' --output text
```

---

## Lab 10 – Spot Instances, Mixed Instances Policy & Chi phí tối ưu

**Mục tiêu:** Hiểu Spot Instance (rẻ hơn On-Demand 60-90% nhưng có thể bị thu hồi), cách dùng Mixed Instances Policy trong ASG để cân bằng chi phí/độ ổn định — kiến thức thường gặp khi vận hành production ở quy mô lớn.

### Console
1. **Launch Instance** như Lab 1, ở phần **Advanced Details → Purchasing option**, chọn **Spot Instances**, giữ Maximum price = mặc định (giá On-Demand).
2. Quan sát instance vẫn launch bình thường nhưng với giá thấp hơn (xem trong **Spot Requests**).
3. Vào **Spot Request** → xem "Interruption behavior" (Terminate/Stop/Hibernate) — với workload chịu được gián đoạn nên để Terminate hoặc Stop.
4. Nâng cao hơn: sửa ASG Lab 6 → **Edit → Instance purchase options → Combine purchase options and instance types**.
5. Cấu hình: On-Demand base = 1 (đảm bảo luôn có ít nhất 1 instance ổn định), On-Demand percentage above base = 20%, còn lại dùng Spot với chiến lược "capacity-optimized" (chọn Spot pool ít bị thu hồi nhất) và nhiều instance type dự phòng (vd `t3.micro`, `t3a.micro`, `t2.micro`) để tăng khả năng luôn có Spot capacity.
6. Theo dõi **Cost Explorer** để so sánh chi phí trước/sau khi áp dụng Spot.

### CLI
```bash
# Request Spot instance đơn lẻ
aws ec2 run-instances --image-id $AMI_ID --instance-type t3.micro \
  --key-name lab1-key --security-group-ids $SG_ID --subnet-id $SUBNET_ID \
  --instance-market-options '{"MarketType":"spot","SpotOptions":{"SpotInstanceType":"one-time"}}' \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=lab10-spot}]'

# ASG với Mixed Instances Policy (On-Demand + Spot)
aws autoscaling create-auto-scaling-group \
  --auto-scaling-group-name lab10-mixed-asg \
  --min-size 1 --max-size 4 --desired-capacity 2 \
  --vpc-zone-identifier "$SUBNET_ID_A,$SUBNET_ID_B" \
  --mixed-instances-policy '{
    "LaunchTemplate": {
      "LaunchTemplateSpecification": {"LaunchTemplateName":"lab5-lt","Version":"$Latest"},
      "Overrides": [
        {"InstanceType":"t3.micro"},
        {"InstanceType":"t3a.micro"},
        {"InstanceType":"t2.micro"}
      ]
    },
    "InstancesDistribution": {
      "OnDemandBaseCapacity": 1,
      "OnDemandPercentageAboveBaseCapacity": 20,
      "SpotAllocationStrategy": "capacity-optimized"
    }
  }'
```

---

## Gợi ý lộ trình học

| Cấp độ | Lab | Chủ đề |
|---|---|---|
| Cơ bản | 1, 2, 3 | Launch instance, EBS, Elastic IP, IMDSv2 |
| Trung cấp | 4, 5 | User Data, AMI, Launch Template |
| Nâng cao | 6, 7, 8 | Auto Scaling, ALB, IAM Role |
| Chuyên sâu | 9, 10 | SSM (quản lý không SSH), Spot & tối ưu chi phí |

**Lưu ý chi phí:** ALB (~0.0225 USD/giờ + LCU), NAT/Elastic IP chưa gắn, EBS volume rời đều tính phí ngay cả khi không dùng — nhớ chạy phần "Dọn dẹp" ở mỗi lab, đặc biệt sau Lab 6-7-10.