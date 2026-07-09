# Giai Đoạn 1: Compute & Network (VPC, EC2, IAM)

**Thời gian:** Tuần 1-2 (6-8 giờ/tuần) | **File trước:** `00-chuan-bi.md`

---

## 🎯 Mục Tiêu

Hiểu và tự tay dựng được một "mạng ảo" (VPC) an toàn, biết cách đặt máy chủ vào đúng chỗ (Public/Private Subnet), và biết cách cấp quyền cho EC2 mà không cần lộ Access Key.

Đây là nền móng của **~90% kiến trúc** sẽ xuất hiện trong đề thi SAA-C03, nên đầu tư kỹ giai đoạn này sẽ giúp các giai đoạn sau nhẹ nhàng hơn nhiều.

---

## 📖 Lý Thuyết Cần Nắm (Học Trước Khi Vào Lab)

### VPC (Virtual Private Cloud)
- **CIDR Block**: dải IP riêng của VPC, ví dụ `10.0.0.0/16` = 65,536 địa chỉ IP
- **Subnet**: chia nhỏ VPC theo Availability Zone. Subnet là **Public** hay **Private** phụ thuộc vào Route Table của nó, KHÔNG phải do đặt tên
- **Internet Gateway (IGW)**: cổng để VPC giao tiếp với Internet, gắn 1-1 với VPC
- **NAT Gateway**: cho phép Private Subnet **ra ngoài** Internet nhưng không ai từ ngoài **vào** được — luôn đặt ở Public Subnet
- **Route Table**: quyết định traffic đi đâu; route `0.0.0.0/0 → IGW` là dấu hiệu của Public Subnet
- **Security Group (SG)**: tường lửa ở cấp Instance, **stateful** (traffic ra tự động được phép quay lại)
- **NACL**: tường lửa ở cấp Subnet, **stateless** (phải tự khai báo cả inbound và outbound)

### EC2
- **AMI (Amazon Machine Image)**: bản snapshot của hệ điều hành + phần mềm cài sẵn
- **Instance Type**: nhóm chữ cái đầu chỉ mục đích (t=general purpose burstable, m=general purpose, c=compute optimized, r=memory optimized)
- **Key Pair**: cặp khóa public/private dùng để SSH, AWS chỉ giữ public key
- **User Data**: script chạy 1 lần duy nhất khi instance khởi tạo lần đầu (dùng để tự động cài đặt phần mềm)
- **IMDSv2**: phiên bản mới của Instance Metadata Service, yêu cầu token trước khi truy vấn — chống lại tấn công SSRF

### IAM
- **User**: định danh cho người/ứng dụng
- **Role**: một tập quyền có thể được "đóng vai" bởi service khác (EC2, Lambda...) mà không cần Access Key cố định
- **Policy**: văn bản JSON định nghĩa quyền (Allow/Deny + Action + Resource)
- **Nguyên tắc Least Privilege**: chỉ cấp đúng quyền cần thiết, không hơn

---

## 🧪 Lab 1.1: Xây Dựng VPC Thủ Công

**Mục tiêu:** Hiểu từng thành phần của VPC bằng cách tự tay tạo, không dùng VPC Wizard.

### Các bước
1. VPC Console → **Create VPC** (chỉ chọn "VPC only", không chọn wizard tự động)
   - Name: `lab-vpc`
   - CIDR: `10.0.0.0/16`
2. Tạo 4 Subnet:
   - `lab-public-1a` — `10.0.1.0/24` — AZ a
   - `lab-public-1b` — `10.0.2.0/24` — AZ b
   - `lab-private-1a` — `10.0.11.0/24` — AZ a
   - `lab-private-1b` — `10.0.12.0/24` — AZ b
3. Tạo Internet Gateway `lab-igw` → Attach vào `lab-vpc`
4. Tạo Route Table `lab-public-rt`:
   - Thêm route `0.0.0.0/0 → lab-igw`
   - Associate với `lab-public-1a` và `lab-public-1b`
5. Route Table mặc định (Main) để nguyên cho Private Subnet (chưa có route ra ngoài)

### Kiểm tra hiểu bài
> Nếu bạn đặt 1 EC2 vào `lab-private-1a` ngay lúc này, nó có ra được Internet không? (Đáp án: Không — vì Route Table của Private Subnet chưa trỏ đi đâu cả)

---

## 🧪 Lab 1.2: NAT Gateway Cho Private Subnet

### Các bước
1. Tạo **Elastic IP** mới
2. VPC Console → NAT Gateways → Create:
   - Đặt ở subnet `lab-public-1a`
   - Gắn Elastic IP vừa tạo
3. Tạo Route Table `lab-private-rt`:
   - Route `0.0.0.0/0 → NAT Gateway`
   - Associate với `lab-private-1a` và `lab-private-1b`
4. Test: đặt 1 EC2 (bước ở Lab 1.3) vào Private Subnet, SSH qua Bastion Host (EC2 ở Public Subnet), từ đó chạy:
```bash
curl -I https://www.google.com
```
Nếu trả về HTTP 200 — Private instance đã ra được Internet qua NAT Gateway.

> 💰 **Cảnh báo chi phí:** NAT Gateway tính phí theo giờ ngay cả khi không dùng. Nhớ xoá sau khi hoàn thành lab liên quan (xem mục Dọn Dẹp cuối file).

---

## 🧪 Lab 1.3: EC2 + Security Group + User Data

### Các bước
1. EC2 Console → Launch Instance
   - AMI: Amazon Linux 2023
   - Instance type: `t3.micro` (Free Tier)
   - Network: `lab-vpc`, subnet `lab-public-1a`, **Auto-assign Public IP: Enable**
   - Key pair: tạo mới, tải file `.pem` về, `chmod 400 key.pem`
2. Security Group `lab-web-sg`:
   - Inbound: SSH (22) từ **My IP** (không mở `0.0.0.0/0` cho SSH!)
   - Inbound: HTTP (80) từ `0.0.0.0/0`
3. User Data (dán vào ô Advanced Details):
```bash
#!/bin/bash
dnf install -y nginx
systemctl enable nginx
systemctl start nginx
echo "<h1>Hello from $(hostname)</h1>" > /usr/share/nginx/html/index.html
```
4. Sau khi instance chạy, mở trình duyệt, truy cập `http://<Public-IP>` để xác nhận Nginx hoạt động

### Troubleshooting thường gặp
- Không truy cập được → kiểm tra lại Security Group đã mở port 80 chưa, và Route Table của subnet đã có route tới IGW chưa
- SSH bị từ chối → kiểm tra IP của bạn có đổi không (dynamic IP), cập nhật lại rule SSH

---

## 🧪 Lab 1.4: IAM Role Thay Vì Access Key

### Các bước
1. IAM → Roles → Create role → Trusted entity: **EC2**
2. Attach policy `AmazonS3ReadOnlyAccess`
3. Đặt tên `ec2-s3-readonly-role`
4. Vào EC2 instance ở Lab 1.3 → Actions → Security → **Modify IAM role** → chọn role vừa tạo
5. SSH vào instance, chạy:
```bash
aws s3 ls
```
Nếu liệt kê được bucket mà **không cần** `aws configure` nhập Access Key — bạn đã hiểu đúng cơ chế Role.

> 🎯 **Đây là điểm SAA-C03 hỏi rất nhiều:** "Cách an toàn nhất để EC2 truy cập S3 là gì?" → Đáp án luôn là IAM Role, không phải Access Key hardcode.

---

## 🧪 Lab 1.5 (Nâng Cao): VPC Peering

1. Tạo VPC thứ 2 `lab-vpc-2` với CIDR khác (ví dụ `10.1.0.0/16`) — **CIDR không được trùng/chồng lấn**
2. VPC → Peering Connections → Create, chọn `lab-vpc` và `lab-vpc-2`
3. Accept peering từ phía VPC còn lại
4. Cập nhật Route Table của cả 2 VPC, thêm route trỏ CIDR của VPC kia qua Peering Connection
5. Đặt 1 EC2 ở mỗi VPC, thử `ping` giữa 2 Private IP

---

## ❓ Câu Hỏi Tình Huống Tự Luyện (Kèm Giải Thích)

**Q1:** Khi nào dùng NAT Instance thay vì NAT Gateway?
> Hầu như không bao giờ nên dùng NAT Instance trong kiến trúc mới — chỉ khi cần custom traffic filtering đặc biệt mà NAT Gateway không hỗ trợ, hoặc cần tiết kiệm chi phí ở quy mô rất nhỏ (nhưng đánh đổi bằng việc phải tự quản lý HA).

**Q2:** Security Group và NACL khác nhau ở điểm nào quan trọng nhất?
> SG là stateful (chỉ cần khai báo 1 chiều), NACL là stateless (phải khai báo cả inbound/outbound). NACL áp dụng ở cấp Subnet nên ảnh hưởng mọi instance trong đó, còn SG áp dụng riêng từng instance.

**Q3:** IMDSv2 giải quyết vấn đề gì?
> Chống tấn công SSRF (Server-Side Request Forgery) — kẻ tấn công không thể lợi dụng ứng dụng web có lỗ hổng để gọi trực tiếp `169.254.169.254` lấy credentials vì IMDSv2 yêu cầu token qua PUT request trước.

---

## 🧹 Dọn Dẹp Tài Nguyên (BẮT BUỘC sau mỗi buổi học)

```bash
# Thứ tự xoá: NAT Gateway → Elastic IP → EC2 → Subnet → IGW → VPC
```
- [ ] Xoá NAT Gateway (Lab 1.2)
- [ ] Release Elastic IP
- [ ] Stop hoặc Terminate EC2 (nếu không cần giữ lại cho lab sau)
- [ ] Giữ lại VPC/Subnet nếu Giai đoạn 2-3 sẽ dùng tiếp (không tốn phí giữ VPC)

---

## ✅ Checklist Hoàn Thành Giai Đoạn 1

- [ ] Tự vẽ lại được sơ đồ VPC với 2 Public + 2 Private Subnet mà không cần xem lại
- [ ] Giải thích được vì sao Private Subnet cần NAT Gateway
- [ ] EC2 chạy Nginx truy cập được qua Public IP
- [ ] EC2 dùng IAM Role gọi được S3 mà không cần Access Key
- [ ] Trả lời đúng cả 3 câu hỏi tình huống ở trên

## 🔜 Bước Tiếp Theo
Chuyển sang `02-storage.md` — Giai đoạn 2: S3, EBS, EFS.