# Bộ Lab AWS VPC – Từ Cơ Bản Đến Nâng Cao

> Yêu cầu chung: đã cài `aws cli v2`, đã `aws configure` với IAM user/role có quyền EC2/VPC.
> Region ví dụ dùng trong bài: `ap-southeast-1` (Singapore). Đổi lại nếu bạn dùng region khác.
> Nhớ **xóa tài nguyên sau mỗi lab** để tránh phát sinh phí (NAT Gateway, VPN, TGW đều tính phí theo giờ).

---

## Lab 1 – Tạo VPC cơ bản + Subnet + Internet Gateway

**Mục tiêu:** Hiểu cấu trúc tối thiểu của 1 VPC: VPC → Subnet → Internet Gateway → Route Table.

**Kiến trúc:** 1 VPC (10.0.0.0/16), 1 subnet public (10.0.1.0/24), 1 IGW, 1 EC2 kiểm tra internet.

### Console
1. Vào **VPC Console → Your VPCs → Create VPC**.
2. Chọn "VPC only", CIDR `10.0.0.0/16`, đặt tên `lab1-vpc`.
3. Vào **Subnets → Create subnet**, chọn `lab1-vpc`, CIDR `10.0.1.0/24`, tên `lab1-public-subnet`.
4. Vào **Internet Gateways → Create IGW**, tên `lab1-igw`, sau đó **Attach to VPC** → chọn `lab1-vpc`.
5. Vào **Route Tables**, tìm route table mặc định của VPC (hoặc tạo mới), thêm route:
   - Destination: `0.0.0.0/0` → Target: `lab1-igw`.
6. Vào tab **Subnet Associations** của route table → Associate với `lab1-public-subnet`.
7. Trong **Subnet settings**, bật **Auto-assign public IPv4** cho subnet này.
8. Launch 1 EC2 (t3.micro) vào subnet này, gán Security Group cho phép SSH (22), sau đó SSH vào và `ping 8.8.8.8` để kiểm tra internet.

### CLI
```bash
# 1. Tạo VPC
VPC_ID=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 \
  --tag-specifications 'ResourceType=vpc,Tags=[{Key=Name,Value=lab1-vpc}]' \
  --query 'Vpc.VpcId' --output text)
echo $VPC_ID

# 2. Tạo Subnet
SUBNET_ID=$(aws ec2 create-subnet --vpc-id $VPC_ID --cidr-block 10.0.1.0/24 \
  --availability-zone ap-southeast-1a \
  --tag-specifications 'ResourceType=subnet,Tags=[{Key=Name,Value=lab1-public-subnet}]' \
  --query 'Subnet.SubnetId' --output text)

# 3. Bật auto-assign public IP
aws ec2 modify-subnet-attribute --subnet-id $SUBNET_ID --map-public-ip-on-launch

# 4. Tạo và attach Internet Gateway
IGW_ID=$(aws ec2 create-internet-gateway \
  --tag-specifications 'ResourceType=internet-gateway,Tags=[{Key=Name,Value=lab1-igw}]' \
  --query 'InternetGateway.InternetGatewayId' --output text)
aws ec2 attach-internet-gateway --vpc-id $VPC_ID --internet-gateway-id $IGW_ID

# 5. Tạo Route Table + route ra internet + associate subnet
RT_ID=$(aws ec2 create-route-table --vpc-id $VPC_ID \
  --tag-specifications 'ResourceType=route-table,Tags=[{Key=Name,Value=lab1-rt}]' \
  --query 'RouteTable.RouteTableId' --output text)
aws ec2 create-route --route-table-id $RT_ID --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW_ID
aws ec2 associate-route-table --subnet-id $SUBNET_ID --route-table-id $RT_ID
```

**Dọn dẹp:**
```bash
aws ec2 delete-route-table --route-table-id $RT_ID
aws ec2 detach-internet-gateway --vpc-id $VPC_ID --internet-gateway-id $IGW_ID
aws ec2 delete-internet-gateway --internet-gateway-id $IGW_ID
aws ec2 delete-subnet --subnet-id $SUBNET_ID
aws ec2 delete-vpc --vpc-id $VPC_ID
```

---

## Lab 2 – Public Subnet + Private Subnet + NAT Gateway

**Mục tiêu:** Hiểu cách 1 instance ở private subnet ra internet gián tiếp qua NAT Gateway (không có public IP).

**Kiến trúc:** VPC 10.0.0.0/16 → public subnet 10.0.1.0/24 (có IGW) + private subnet 10.0.2.0/24 (ra internet qua NAT đặt ở public subnet).

### Console
1. Tạo VPC `lab2-vpc` (10.0.0.0/16), 2 subnet: `public-10.0.1.0/24`, `private-10.0.2.0/24`.
2. Tạo IGW, attach vào VPC.
3. Route table public: `0.0.0.0/0 → IGW`, associate với public subnet.
4. **VPC → NAT Gateways → Create NAT Gateway**: chọn public subnet, tạo Elastic IP mới, attach.
5. Route table private: `0.0.0.0/0 → NAT Gateway`, associate với private subnet.
6. Launch EC2 ở private subnet (không public IP). Launch EC2 ở public subnet làm "bastion" để SSH vào private instance qua nó, sau đó test `curl https://www.google.com` từ private instance.

### CLI
```bash
VPC_ID=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 \
  --tag-specifications 'ResourceType=vpc,Tags=[{Key=Name,Value=lab2-vpc}]' \
  --query 'Vpc.VpcId' --output text)

PUB_SUBNET=$(aws ec2 create-subnet --vpc-id $VPC_ID --cidr-block 10.0.1.0/24 \
  --availability-zone ap-southeast-1a --query 'Subnet.SubnetId' --output text)
PRIV_SUBNET=$(aws ec2 create-subnet --vpc-id $VPC_ID --cidr-block 10.0.2.0/24 \
  --availability-zone ap-southeast-1a --query 'Subnet.SubnetId' --output text)

aws ec2 modify-subnet-attribute --subnet-id $PUB_SUBNET --map-public-ip-on-launch

IGW_ID=$(aws ec2 create-internet-gateway --query 'InternetGateway.InternetGatewayId' --output text)
aws ec2 attach-internet-gateway --vpc-id $VPC_ID --internet-gateway-id $IGW_ID

PUB_RT=$(aws ec2 create-route-table --vpc-id $VPC_ID --query 'RouteTable.RouteTableId' --output text)
aws ec2 create-route --route-table-id $PUB_RT --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW_ID
aws ec2 associate-route-table --subnet-id $PUB_SUBNET --route-table-id $PUB_RT

# Elastic IP + NAT Gateway (đặt trong public subnet)
EIP_ALLOC=$(aws ec2 allocate-address --domain vpc --query 'AllocationId' --output text)
NAT_ID=$(aws ec2 create-nat-gateway --subnet-id $PUB_SUBNET --allocation-id $EIP_ALLOC \
  --query 'NatGateway.NatGatewayId' --output text)

# Đợi NAT Gateway available (mất 1-3 phút)
aws ec2 wait nat-gateway-available --nat-gateway-ids $NAT_ID

PRIV_RT=$(aws ec2 create-route-table --vpc-id $VPC_ID --query 'RouteTable.RouteTableId' --output text)
aws ec2 create-route --route-table-id $PRIV_RT --destination-cidr-block 0.0.0.0/0 --nat-gateway-id $NAT_ID
aws ec2 associate-route-table --subnet-id $PRIV_SUBNET --route-table-id $PRIV_RT
```

**Dọn dẹp (thứ tự quan trọng — NAT Gateway phải xóa trước, đợi vài phút trước khi release EIP):**
```bash
aws ec2 delete-nat-gateway --nat-gateway-id $NAT_ID
aws ec2 wait nat-gateway-deleted --nat-gateway-ids $NAT_ID
aws ec2 release-address --allocation-id $EIP_ALLOC
```

---

## Lab 3 – Security Group vs Network ACL

**Mục tiêu:** Phân biệt tường lửa **stateful** (Security Group) và **stateless** (NACL).

**Kịch bản:** 1 EC2 trong subnet. Security Group chỉ mở port 22, 80. NACL sẽ được cấu hình để chặn port 80 dù SG cho phép — chứng minh NACL đứng trước và có quyền chặn dù SG allow.

### Console
1. **EC2 → Security Groups → Create**: `lab3-sg`, inbound rule: SSH (22) từ IP của bạn, HTTP (80) từ `0.0.0.0/0`.
2. Launch EC2 với SG này, cài `httpd`/`nginx`, kiểm tra truy cập port 80 OK.
3. **VPC → Network ACLs → Create NACL** trong VPC đó, associate với subnet chứa EC2.
4. Thêm Inbound rule: rule 100, deny port 80 từ `0.0.0.0/0`; rule 200, allow tất cả các port khác.
5. Thêm Outbound rule tương tự (allow tất cả) — NACL là stateless nên **phải** khai báo cả 2 chiều.
6. Test lại port 80 → sẽ bị chặn dù SG vẫn allow → chứng minh NACL override ở tầng subnet.

### CLI
```bash
# Security group
SG_ID=$(aws ec2 create-security-group --group-name lab3-sg --description "lab3" \
  --vpc-id $VPC_ID --query 'GroupId' --output text)
aws ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 22 --cidr YOUR_IP/32
aws ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 80 --cidr 0.0.0.0/0

# Network ACL
NACL_ID=$(aws ec2 create-network-acl --vpc-id $VPC_ID --query 'NetworkAcl.NetworkAclId' --output text)
aws ec2 replace-network-acl-association --association-id <ASSOC_ID> --network-acl-id $NACL_ID

# Deny port 80 inbound (rule number thấp = ưu tiên cao)
aws ec2 create-network-acl-entry --network-acl-id $NACL_ID --rule-number 100 \
  --protocol tcp --port-range From=80,To=80 --cidr-block 0.0.0.0/0 --rule-action deny --ingress

# Allow tất cả rule khác
aws ec2 create-network-acl-entry --network-acl-id $NACL_ID --rule-number 200 \
  --protocol -1 --cidr-block 0.0.0.0/0 --rule-action allow --ingress
aws ec2 create-network-acl-entry --network-acl-id $NACL_ID --rule-number 200 \
  --protocol -1 --cidr-block 0.0.0.0/0 --rule-action allow --egress
```
> Lấy `ASSOC_ID` bằng `aws ec2 describe-network-acls --filters Name=vpc-id,Values=$VPC_ID`.

---

## Lab 4 – VPC Peering (kết nối 2 VPC)

**Mục tiêu:** Kết nối 2 VPC riêng biệt (có thể khác region) để giao tiếp private với nhau.

**Kiến trúc:** VPC A (10.0.0.0/16) và VPC B (10.1.0.0/16), peering 2 chiều, cập nhật route table cả 2 bên.

### Console
1. Tạo 2 VPC: `lab4-vpc-a` (10.0.0.0/16), `lab4-vpc-b` (10.1.0.0/16), mỗi VPC 1 subnet + 1 EC2.
2. **VPC → Peering Connections → Create Peering Connection**: Requester = VPC A, Accepter = VPC B (cùng account/khác account đều được).
3. Sang VPC B (nếu khác account phải login account đó) → **Peering Connections → Actions → Accept Request**.
4. Vào Route Table của subnet VPC A → thêm route: `10.1.0.0/16 → pcx-xxxx`.
5. Vào Route Table của subnet VPC B → thêm route: `10.0.0.0/16 → pcx-xxxx`.
6. Cập nhật Security Group 2 bên cho phép traffic từ CIDR còn lại.
7. Test `ping` giữa 2 EC2 bằng private IP.

### CLI
```bash
PCX_ID=$(aws ec2 create-vpc-peering-connection \
  --vpc-id $VPC_A_ID --peer-vpc-id $VPC_B_ID \
  --query 'VpcPeeringConnection.VpcPeeringConnectionId' --output text)

aws ec2 accept-vpc-peering-connection --vpc-peering-connection-id $PCX_ID

# Route ở VPC A trỏ sang VPC B
aws ec2 create-route --route-table-id $RT_A_ID \
  --destination-cidr-block 10.1.0.0/16 --vpc-peering-connection-id $PCX_ID

# Route ở VPC B trỏ sang VPC A
aws ec2 create-route --route-table-id $RT_B_ID \
  --destination-cidr-block 10.0.0.0/16 --vpc-peering-connection-id $PCX_ID
```

---

## Lab 5 – VPC Endpoint (Gateway & Interface)

**Mục tiêu:** Truy cập S3/DynamoDB (Gateway Endpoint) hoặc các dịch vụ AWS khác như SSM, ECR (Interface Endpoint/PrivateLink) mà **không đi qua internet/NAT**.

### Console – Gateway Endpoint (S3)
1. **VPC → Endpoints → Create Endpoint**.
2. Service category: AWS services, tìm `com.amazonaws.<region>.s3`, Type = **Gateway**.
3. Chọn VPC, chọn route table của private subnet (endpoint sẽ tự thêm route đến S3 prefix list).
4. Từ EC2 ở private subnet (không có NAT), chạy `aws s3 ls` → vẫn hoạt động nhờ endpoint dù không có internet.

### Console – Interface Endpoint (SSM, để quản lý EC2 không cần SSH)
1. Tạo Endpoint, chọn `com.amazonaws.<region>.ssm`, Type = **Interface**.
2. Chọn subnet + Security Group cho phép port 443 từ trong VPC.
3. Lặp lại cho `ssmmessages` và `ec2messages` (cả 3 cần thiết để Session Manager hoạt động).
4. Vào EC2 → Connect → Session Manager để SSH không cần key/port 22 mở.

### CLI
```bash
# Gateway endpoint cho S3
aws ec2 create-vpc-endpoint --vpc-id $VPC_ID \
  --service-name com.amazonaws.ap-southeast-1.s3 \
  --route-table-ids $PRIV_RT --vpc-endpoint-type Gateway

# Interface endpoint cho SSM
aws ec2 create-vpc-endpoint --vpc-id $VPC_ID \
  --service-name com.amazonaws.ap-southeast-1.ssm \
  --vpc-endpoint-type Interface \
  --subnet-ids $PRIV_SUBNET \
  --security-group-ids $SG_ID
```

---

## Lab 6 – VPC Flow Logs (giám sát traffic)

**Mục tiêu:** Ghi log toàn bộ traffic đi vào/ra khỏi ENI, Subnet, hoặc VPC để phục vụ debug/audit — gửi vào CloudWatch Logs hoặc S3.

### Console
1. Tạo CloudWatch Log Group tên `/vpc/flowlogs`.
2. Tạo IAM Role cho Flow Logs (hoặc để Console tự tạo).
3. **VPC → Your VPCs → chọn VPC → Flow Logs → Create flow log**.
4. Filter: `All` (accept + reject), Destination: CloudWatch Logs, chọn Log Group + Role ở trên.
5. Tạo 1 request bị reject (vd SSH vào port đang bị SG chặn) → vào CloudWatch Logs Insights kiểm tra dòng log có `REJECT`.

### CLI
```bash
LOG_GROUP="/vpc/flowlogs"
aws logs create-log-group --log-group-name $LOG_GROUP

ROLE_ARN=$(aws iam get-role --role-name flowlogsRole --query 'Role.Arn' --output text)

aws ec2 create-flow-logs \
  --resource-type VPC --resource-ids $VPC_ID \
  --traffic-type ALL \
  --log-destination-type cloud-watch-logs \
  --log-group-name $LOG_GROUP \
  --deliver-logs-permission-arn $ROLE_ARN
```

**Query nhanh bằng CloudWatch Logs Insights:**
```
fields @timestamp, srcAddr, dstAddr, dstPort, action
| filter action = "REJECT"
| sort @timestamp desc
| limit 20
```

---

## Lab 7 – Multi-AZ High Availability Architecture

**Mục tiêu:** Thiết kế VPC chuẩn production: 2 AZ, mỗi AZ có 1 public + 1 private subnet, NAT Gateway riêng mỗi AZ (tránh single point of failure), ALB ở public, EC2/ASG ở private.

**Kiến trúc:**
```
VPC 10.0.0.0/16
 ├─ AZ-a: public 10.0.1.0/24, private 10.0.11.0/24, NAT-a
 └─ AZ-b: public 10.0.2.0/24, private 10.0.12.0/24, NAT-b
ALB (public subnets) → Target Group → EC2 Auto Scaling Group (private subnets)
```

### Console
1. Tạo VPC + 4 subnet như trên (2 public, 2 private, 2 AZ khác nhau).
2. Tạo 1 IGW, attach.
3. Tạo **2 NAT Gateway** — mỗi cái ở 1 public subnet riêng, mỗi cái có EIP riêng.
4. 2 Route Table private riêng biệt, mỗi cái trỏ `0.0.0.0/0` về NAT Gateway cùng AZ.
5. 1 Route Table public dùng chung, trỏ `0.0.0.0/0 → IGW`.
6. **EC2 → Load Balancers → Create ALB**: chọn cả 2 public subnet.
7. **EC2 → Auto Scaling Groups**: Launch Template + chọn cả 2 private subnet, gắn Target Group của ALB, min/max/desired = 2/4/2.
8. Test: tắt 1 EC2 → ASG tự thay thế; tắt 1 AZ (giả lập) → traffic vẫn chạy qua AZ còn lại.

### CLI (tóm tắt các lệnh chính, tương tự Lab 2 nhưng nhân đôi theo AZ)
```bash
for az in a b; do
  case $az in
    a) AZ_NAME=ap-southeast-1a; PUB_CIDR=10.0.1.0/24; PRIV_CIDR=10.0.11.0/24;;
    b) AZ_NAME=ap-southeast-1b; PUB_CIDR=10.0.2.0/24; PRIV_CIDR=10.0.12.0/24;;
  esac
  echo "Tạo subnet cho AZ $AZ_NAME..."
  # lặp lại các bước create-subnet, create-nat-gateway, create-route-table như Lab 2
done

# Tạo ALB
aws elbv2 create-load-balancer --name lab7-alb --type application \
  --subnets $PUB_SUBNET_A $PUB_SUBNET_B --security-groups $ALB_SG_ID

# Tạo Target Group
aws elbv2 create-target-group --name lab7-tg --protocol HTTP --port 80 \
  --vpc-id $VPC_ID --target-type instance

# Tạo Auto Scaling Group (cần Launch Template tạo trước)
aws autoscaling create-auto-scaling-group --auto-scaling-group-name lab7-asg \
  --launch-template LaunchTemplateName=lab7-lt,Version='$Latest' \
  --min-size 2 --max-size 4 --desired-capacity 2 \
  --vpc-zone-identifier "$PRIV_SUBNET_A,$PRIV_SUBNET_B" \
  --target-group-arns $(aws elbv2 describe-target-groups --names lab7-tg --query 'TargetGroups[0].TargetGroupArn' --output text)
```

---

## Lab 8 – Transit Gateway (kết nối nhiều VPC dạng hub-and-spoke)

**Mục tiêu:** Thay vì peering từng cặp VPC (mesh phức tạp), dùng 1 Transit Gateway làm hub trung tâm kết nối nhiều VPC.

### Console
1. **VPC → Transit Gateways → Create Transit Gateway**, tên `lab8-tgw`.
2. Tạo 3 VPC (A, B, C), mỗi VPC 1 subnet.
3. **Transit Gateway Attachments → Create**: attach từng VPC (chọn subnet tương ứng) vào TGW — làm 3 lần.
4. Vào **Transit Gateway Route Tables** (mặc định TGW tự tạo 1 cái), kiểm tra các route đã tự động propagate.
5. Ở Route Table của mỗi VPC, thêm route đến CIDR của 2 VPC còn lại, Target = Transit Gateway.
6. Test ping giữa EC2 ở VPC A và VPC C (qua trung gian TGW, không cần peering trực tiếp).

### CLI
```bash
TGW_ID=$(aws ec2 create-transit-gateway --description "lab8-tgw" \
  --query 'TransitGateway.TransitGatewayId' --output text)

aws ec2 wait transit-gateway-available --transit-gateway-ids $TGW_ID

# Attach từng VPC
ATT_A=$(aws ec2 create-transit-gateway-vpc-attachment \
  --transit-gateway-id $TGW_ID --vpc-id $VPC_A_ID --subnet-ids $SUBNET_A_ID \
  --query 'TransitGatewayVpcAttachment.TransitGatewayAttachmentId' --output text)
ATT_B=$(aws ec2 create-transit-gateway-vpc-attachment \
  --transit-gateway-id $TGW_ID --vpc-id $VPC_B_ID --subnet-ids $SUBNET_B_ID \
  --query 'TransitGatewayVpcAttachment.TransitGatewayAttachmentId' --output text)

# Thêm route ở VPC A trỏ đến VPC B qua TGW
aws ec2 create-route --route-table-id $RT_A_ID \
  --destination-cidr-block 10.1.0.0/16 --transit-gateway-id $TGW_ID
```

---

## Lab 9 – Site-to-Site VPN (kết nối VPC với on-premises)

**Mục tiêu:** Mô phỏng kết nối VPN IPsec giữa VPC AWS và mạng "on-premises" (dùng 1 VPC thứ 2 hoặc 1 EC2 chạy strongSwan để giả lập Customer Gateway).

### Console
1. Tạo **Customer Gateway**: `VPC Console → Customer Gateways → Create` — nhập Public IP của thiết bị on-prem (hoặc EC2 giả lập), BGP ASN (vd 65000).
2. Tạo **Virtual Private Gateway**, attach vào VPC.
3. **Site-to-Site VPN Connections → Create VPN Connection**: chọn VGW + Customer Gateway vừa tạo, Routing = Static (nếu không có BGP) và khai báo static route CIDR on-prem.
4. Download file cấu hình VPN (chọn vendor tương ứng, vd Generic/strongSwan) — dùng để cấu hình phía on-premises.
5. Bật **Route Propagation** trên Route Table của VPC để route tự học từ VGW.
6. Kiểm tra trạng thái Tunnel (2 tunnel để HA) chuyển sang UP trong Console.

### CLI
```bash
CGW_ID=$(aws ec2 create-customer-gateway --type ipsec.1 \
  --public-ip <ON_PREM_PUBLIC_IP> --bgp-asn 65000 \
  --query 'CustomerGateway.CustomerGatewayId' --output text)

VGW_ID=$(aws ec2 create-vpn-gateway --type ipsec.1 \
  --query 'VpnGateway.VpnGatewayId' --output text)
aws ec2 attach-vpn-gateway --vpn-gateway-id $VGW_ID --vpc-id $VPC_ID

VPN_ID=$(aws ec2 create-vpn-connection --type ipsec.1 \
  --customer-gateway-id $CGW_ID --vpn-gateway-id $VGW_ID \
  --options StaticRoutesOnly=true \
  --query 'VpnConnection.VpnConnectionId' --output text)

aws ec2 create-vpn-connection-route --vpn-connection-id $VPN_ID \
  --destination-cidr-block 192.168.0.0/16   # CIDR phía on-prem

# Bật route propagation
aws ec2 enable-vgw-route-propagation --route-table-id $RT_ID --gateway-id $VGW_ID
```

---

## Lab 10 – VPC Sharing & Network Firewall (nâng cao)

**Mục tiêu:** 2 nội dung nâng cao thường gặp trong môi trường doanh nghiệp:
- **(a) RAM VPC Sharing**: chia sẻ subnet giữa nhiều account trong AWS Organizations.
- **(b) AWS Network Firewall**: kiểm soát traffic ra/vào ở tầng L3-L7 (thay/bổ sung cho NACL+SG).

### Console – (a) VPC Sharing
1. **AWS RAM (Resource Access Manager) → Create Resource Share**.
2. Resource type: Subnet, chọn các subnet muốn share.
3. Principals: nhập Account ID hoặc OU trong Organization.
4. Account được share vào **VPC Console** sẽ thấy subnet đó xuất hiện, có thể launch EC2 vào nhưng **không thể chỉnh sửa route table/NACL** (chỉ owner account làm được).

### Console – (b) Network Firewall
1. **VPC → Firewalls → Create firewall**: chọn VPC, chọn subnet riêng cho firewall (dedicated subnet).
2. Tạo **Firewall Policy** với rule group, vd chặn domain theo danh sách (domain filtering) hoặc theo 5-tuple.
3. Cập nhật route table: traffic từ subnet bảo vệ → route đến Firewall Endpoint thay vì thẳng ra IGW/NAT.
4. Test truy cập 1 domain bị chặn trong rule group → xác nhận bị deny và log ghi lại trong CloudWatch/S3 (nếu đã cấu hình logging).

### CLI – (a) RAM Sharing
```bash
aws ram create-resource-share --name lab10-share \
  --resource-arns arn:aws:ec2:ap-southeast-1:<ACCOUNT_ID>:subnet/$SUBNET_ID \
  --principals <TARGET_ACCOUNT_ID>
```

### CLI – (b) Network Firewall (rút gọn)
```bash
aws network-firewall create-firewall \
  --firewall-name lab10-fw \
  --vpc-id $VPC_ID \
  --subnet-mappings SubnetId=$FIREWALL_SUBNET_ID \
  --firewall-policy-arn <POLICY_ARN>
```

---

## Gợi ý lộ trình học

| Cấp độ | Lab | Chủ đề |
|---|---|---|
| Cơ bản | 1, 2 | VPC, Subnet, IGW, NAT |
| Trung cấp | 3, 4, 5, 6 | SG/NACL, Peering, Endpoint, Flow Logs |
| Nâng cao | 7, 8 | Multi-AZ HA, Transit Gateway |
| Chuyên sâu | 9, 10 | VPN, VPC Sharing, Network Firewall |

**Lưu ý về chi phí:** NAT Gateway (~0.045 USD/giờ + data), VPN Connection, Transit Gateway attachment, Network Firewall đều tính phí ngay cả khi idle — nên xóa ngay sau khi lab xong nếu chỉ để học.