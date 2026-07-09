# Giai Đoạn 7: Infrastructure as Code (Terraform & CloudFormation)

**Thời gian:** Tuần 9 (5-6 giờ) | **File trước:** `06-migration-dr.md`

---

## 🎯 Mục Tiêu

Chuyển từ "click chuột trên Console" sang "code hoá hạ tầng" — kỹ năng thực chiến quan trọng nhất khi đi làm, đồng thời là cách ôn tập lại toàn bộ kiến trúc đã học ở các giai đoạn trước một cách chủ động. Phần này không nằm trực tiếp trong đề thi SAA-C03 nhưng giúp bạn hiểu sâu hơn rất nhiều so với chỉ click Console.

---

## 📖 Lý Thuyết Cần Nắm

### CloudFormation
- Dịch vụ IaC **native** của AWS, viết bằng YAML hoặc JSON
- **Template**: định nghĩa resource cần tạo
- **Stack**: 1 lần deploy của template, CloudFormation tự quản lý dependency và rollback nếu lỗi
- **Change Set**: xem trước những gì sẽ thay đổi trước khi apply thật

### Terraform
- Công cụ IaC của HashiCorp, **đa nền tảng** (không chỉ AWS), được dùng phổ biến nhất trong doanh nghiệp thực tế
- **State file**: Terraform lưu trạng thái hạ tầng hiện tại để tính toán diff cho lần apply tiếp theo
- **Plan → Apply → Destroy**: quy trình 3 bước chuẩn, `plan` luôn được xem trước khi `apply`

### Vì sao nên học cả 2?
- CloudFormation: nếu công ty làm thuần AWS, không cần cài thêm công cụ ngoài
- Terraform: linh hoạt hơn, dùng được đa cloud, là kỹ năng được yêu cầu nhiều nhất trong tin tuyển dụng DevOps/Cloud hiện nay

---

## 🧪 Lab 7.1: CloudFormation — Tạo Lại VPC + EC2

Tạo file `vpc-ec2.yaml`:
```yaml
AWSTemplateFormatVersion: '2010-09-09'
Resources:
  LabVPC:
    Type: AWS::EC2::VPC
    Properties:
      CidrBlock: 10.0.0.0/16
      Tags:
        - Key: Name
          Value: lab-vpc-cfn

  PublicSubnet:
    Type: AWS::EC2::Subnet
    Properties:
      VpcId: !Ref LabVPC
      CidrBlock: 10.0.1.0/24
      AvailabilityZone: !Select [0, !GetAZs '']
      MapPublicIpOnLaunch: true

  IGW:
    Type: AWS::EC2::InternetGateway

  AttachIGW:
    Type: AWS::EC2::VPCGatewayAttachment
    Properties:
      VpcId: !Ref LabVPC
      InternetGatewayId: !Ref IGW

  PublicRouteTable:
    Type: AWS::EC2::RouteTable
    Properties:
      VpcId: !Ref LabVPC

  PublicRoute:
    Type: AWS::EC2::Route
    DependsOn: AttachIGW
    Properties:
      RouteTableId: !Ref PublicRouteTable
      DestinationCidrBlock: 0.0.0.0/0
      GatewayId: !Ref IGW

  SubnetRouteAssoc:
    Type: AWS::EC2::SubnetRouteTableAssociation
    Properties:
      SubnetId: !Ref PublicSubnet
      RouteTableId: !Ref PublicRouteTable

  WebSG:
    Type: AWS::EC2::SecurityGroup
    Properties:
      GroupDescription: Allow HTTP and SSH
      VpcId: !Ref LabVPC
      SecurityGroupIngress:
        - IpProtocol: tcp
          FromPort: 80
          ToPort: 80
          CidrIp: 0.0.0.0/0
        - IpProtocol: tcp
          FromPort: 22
          ToPort: 22
          CidrIp: 0.0.0.0/0

  WebServer:
    Type: AWS::EC2::Instance
    Properties:
      InstanceType: t3.micro
      ImageId: ami-0c1907b6d738188e5   # kiểm tra AMI ID mới nhất theo region
      SubnetId: !Ref PublicSubnet
      SecurityGroupIds:
        - !Ref WebSG
      UserData:
        Fn::Base64: |
          #!/bin/bash
          dnf install -y nginx
          systemctl enable nginx
          systemctl start nginx
```

Triển khai:
```bash
aws cloudformation deploy \
  --template-file vpc-ec2.yaml \
  --stack-name lab-cfn-stack
```

Kiểm tra:
```bash
aws cloudformation describe-stacks --stack-name lab-cfn-stack
```

Xoá sạch (rất quan trọng để tránh phí):
```bash
aws cloudformation delete-stack --stack-name lab-cfn-stack
```

---

## 🧪 Lab 7.2: Terraform — Tạo Lại Hạ Tầng Tương Tự

### Cài đặt
```bash
# macOS
brew install terraform
# hoặc tải binary từ terraform.io
terraform -version
```

### File `main.tf`
```hcl
provider "aws" {
  region = "ap-southeast-1"
}

resource "aws_vpc" "lab" {
  cidr_block = "10.0.0.0/16"
  tags = { Name = "lab-vpc-tf" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  availability_zone       = "ap-southeast-1a"
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.lab.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "web" {
  vpc_id = aws_vpc.lab.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web" {
  ami                    = "ami-0c1907b6d738188e5"
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]
  user_data              = <<-EOF
              #!/bin/bash
              dnf install -y nginx
              systemctl enable nginx
              systemctl start nginx
              EOF
  tags = { Name = "lab-web-tf" }
}

output "web_public_ip" {
  value = aws_instance.web.public_ip
}
```

### Chạy
```bash
terraform init      # tải provider AWS
terraform plan       # xem trước thay đổi
terraform apply      # gõ "yes" để xác nhận
```

Sau khi apply xong, `terraform output` sẽ cho ra Public IP để test truy cập web.

### Dọn dẹp
```bash
terraform destroy    # gõ "yes" để xác nhận xoá toàn bộ
```

---

## 🎓 Bài Tập Mở Rộng (Tự Làm Để Củng Cố)

1. Thêm biến `variable "instance_type"` vào Terraform thay vì hardcode `t3.micro`
2. Viết thêm `aws_db_instance` resource để tạo lại RDS bằng Terraform (ôn lại Giai đoạn 3)
3. Tách file thành nhiều module: `network/`, `compute/`, `database/`
4. Thử lưu Terraform state trên S3 backend (`backend "s3"`) thay vì local — đây là cách làm chuẩn khi làm việc nhóm

---

## ❓ Câu Hỏi Tình Huống Tự Luyện

**Q1:** Vì sao Terraform cần "state file" trong khi CloudFormation thì không cần bạn tự quản lý?
> CloudFormation tự lưu trạng thái stack trong chính dịch vụ AWS, còn Terraform là công cụ bên thứ 3 nên phải tự lưu state (local hoặc remote backend như S3) để biết resource nào đã tồn tại và tính diff.

**Q2:** Khi nào nên chọn CloudFormation thay vì Terraform trong môi trường doanh nghiệp?
> Khi hạ tầng thuần AWS, muốn tích hợp sâu với các dịch vụ AWS-native (StackSets cho multi-account, tích hợp Service Catalog...) mà không muốn quản lý thêm state file hay công cụ bên thứ 3.

---

## ✅ Checklist Hoàn Thành Giai Đoạn 7
- [ ] Deploy thành công VPC + EC2 bằng CloudFormation
- [ ] Deploy thành công VPC + EC2 bằng Terraform
- [ ] Hiểu khái niệm State file và vì sao cần `plan` trước `apply`
- [ ] Đã `destroy`/`delete-stack` sạch sẽ, không còn tài nguyên phát sinh phí

## 🔜 Bước Tiếp Theo
Chuyển sang `08-on-luyen-thi.md` — Tuần 10: Ôn luyện & thi thử.