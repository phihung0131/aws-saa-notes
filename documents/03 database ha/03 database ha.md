# Giai Đoạn 3: Database & High Availability

**Thời gian:** Tuần 4-5 (6-8 giờ/tuần) | **File trước:** `02-storage.md`

---

## 🎯 Mục Tiêu

Đây là giai đoạn **quan trọng nhất** của SAA-C03 — thiết kế hệ thống chịu tải cao và không sập khi 1 server hoặc 1 AZ gặp sự cố. Kiến trúc ALB + ASG + RDS Multi-AZ gần như chắc chắn xuất hiện trong đề thi dưới nhiều dạng câu hỏi khác nhau.

---

## 📖 Lý Thuyết Cần Nắm

### Elastic Load Balancer
- **ALB (Application Load Balancer)**: hoạt động ở Layer 7, route theo path/host header, dùng cho HTTP/HTTPS
- **NLB (Network Load Balancer)**: Layer 4, hiệu năng cực cao, dùng cho TCP/UDP, giữ nguyên IP nguồn
- **Target Group**: nhóm các EC2/Lambda/IP mà Load Balancer phân phối traffic tới
- **Health Check**: LB tự động ngừng gửi traffic tới target "unhealthy"

### Auto Scaling Group (ASG)
- **Launch Template**: định nghĩa cấu hình instance sẽ được tạo ra (AMI, instance type, User Data...)
- **Scaling Policy**:
  - `Target Tracking` → giữ 1 metric ở mức mục tiêu (ví dụ CPU 70%) — dễ dùng nhất, khuyến nghị mặc định
  - `Step Scaling` → tăng/giảm theo bậc dựa trên mức độ vượt ngưỡng
  - `Scheduled Scaling` → tăng/giảm theo lịch biết trước (ví dụ Black Friday)
- ASG trải instance qua **nhiều AZ** để chịu được sự cố mất cả 1 AZ

### RDS (Relational Database Service)
- **Multi-AZ**: có 1 bản standby đồng bộ đồng thời ở AZ khác, tự động failover khi primary gặp sự cố (mục đích: **High Availability**, KHÔNG phải để tăng hiệu năng đọc)
- **Read Replica**: bản sao chỉ đọc, đồng bộ bất đồng bộ (async), dùng để **scale read traffic**, có thể đặt ở region khác
- **Automated Backup**: backup point-in-time, giữ theo retention period (1-35 ngày)

### DynamoDB
- NoSQL, **Partition Key** (bắt buộc) + **Sort Key** (tuỳ chọn)
- **On-demand capacity**: tự scale theo traffic, trả tiền theo request
- **Provisioned capacity**: đặt trước Read/Write Capacity Unit, rẻ hơn nếu traffic ổn định
- **DAX (DynamoDB Accelerator)**: cache layer cho DynamoDB, giảm độ trễ xuống mili-giây

### So sánh nhanh RDS vs DynamoDB
| Tiêu chí | RDS | DynamoDB |
|---|---|---|
| Mô hình dữ liệu | Quan hệ (bảng, JOIN) | NoSQL key-value/document |
| Schema | Cố định | Linh hoạt |
| Scale | Theo chiều dọc (đổi instance size) + Read Replica | Tự động scale ngang gần như vô hạn |
| Use case | Dữ liệu có quan hệ phức tạp, giao dịch ACID | Traffic cực lớn, cần độ trễ thấp, schema đơn giản |

---

## 🧪 Lab 3.1: ALB + Auto Scaling Group (Lab Kinh Điển Nhất)

### Bước 1: Launch Template
1. EC2 → Launch Templates → Create
   - AMI: Amazon Linux 2023, Instance type: `t3.micro`
   - Security Group: mở port 80 từ ALB Security Group (tạo riêng 1 SG cho ALB trước, mở port 80 từ `0.0.0.0/0`)
   - User Data:
```bash
#!/bin/bash
dnf install -y nginx
systemctl enable nginx
systemctl start nginx
echo "<h1>Server: $(hostname)</h1>" > /usr/share/nginx/html/index.html
```

### Bước 2: Target Group & ALB
1. EC2 → Target Groups → Create, protocol HTTP port 80, target type: Instance
2. EC2 → Load Balancers → Create ALB
   - Scheme: internet-facing
   - Chọn cả `lab-public-1a` và `lab-public-1b`
   - Listener HTTP:80 → forward tới Target Group vừa tạo

### Bước 3: Auto Scaling Group
1. EC2 → Auto Scaling Groups → Create, dùng Launch Template ở Bước 1
2. Chọn subnet `lab-public-1a` và `lab-public-1b` (trải 2 AZ)
3. Attach vào Target Group đã tạo
4. Group size: Min 2, Desired 2, Max 4
5. Scaling Policy: **Target Tracking**, metric `Average CPU Utilization`, target value `70`

### Bước 4: Test Load
SSH vào 1 instance trong ASG:
```bash
sudo dnf install -y stress
stress --cpu 4 --timeout 300
```
Quan sát trong CloudWatch/ASG: CPU tăng vượt 70% → ASG tự động launch thêm instance mới sau vài phút.

### Troubleshooting
- ALB trả 502/503 → kiểm tra Health Check path (`/`) và Security Group instance có cho phép traffic từ SG của ALB không
- ASG không scale → kiểm tra CloudWatch Alarm đã được tạo tự động chưa (do Target Tracking tự tạo)

---

## 🧪 Lab 3.2: RDS Multi-AZ + Failover Test

1. RDS → Create database
   - Engine: MySQL (hoặc PostgreSQL)
   - Template: **Dev/Test** (để có tuỳ chọn Multi-AZ mà vẫn dùng instance nhỏ `db.t3.micro`)
   - Multi-AZ deployment: **Yes**
   - VPC: `lab-vpc`, đặt DB Subnet Group gồm 2 Private Subnet
   - Security Group: cho phép port 3306 từ Security Group của EC2 ở Giai đoạn 1
2. Từ EC2, cài MySQL client và kết nối:
```bash
sudo dnf install -y mariadb105
mysql -h <RDS-endpoint> -u admin -p
```
3. Tạo bảng test, insert vài dòng dữ liệu
4. RDS Console → chọn instance → Actions → **Reboot** → tick **"Reboot with failover"**
5. Bấm stopwatch, liên tục chạy `SELECT NOW();` từ MySQL client để đo thời gian mất kết nối (thường 60-120 giây)

> 🎯 **Điểm thi hay hỏi:** Multi-AZ bảo vệ khỏi sự cố hạ tầng (mất AZ, hardware fail) chứ **KHÔNG** bảo vệ khỏi lỗi logic (ví dụ `DROP TABLE` nhầm) — vì standby đồng bộ ngay lập tức, lỗi sẽ nhân bản luôn.

---

## 🧪 Lab 3.3: RDS Read Replica

1. RDS → chọn instance chính → Actions → **Create read replica**
2. Đặt ở AZ khác hoặc region khác (thử region khác để hiểu cross-region replica)
3. Viết script Python đơn giản: ghi vào Master, đọc từ Replica endpoint
```python
import pymysql
# Kết nối Master để INSERT, kết nối Replica endpoint để SELECT
```
4. Quan sát độ trễ đồng bộ (thường vài trăm ms đến vài giây)

---

## 🧪 Lab 3.4: DynamoDB Cơ Bản

1. DynamoDB → Create table
   - Table name: `Users`
   - Partition key: `userId` (String)
2. Dùng CLI insert item:
```bash
aws dynamodb put-item --table-name Users \
  --item '{"userId": {"S": "u001"}, "name": {"S": "Nguyen Van A"}}'
```
3. Query lại:
```bash
aws dynamodb get-item --table-name Users --key '{"userId": {"S": "u001"}}'
```
4. So sánh: thử tưởng tượng bảng này có 10 triệu user, traffic 50,000 request/giây — RDS có xử lý nổi không? (Gợi ý: DynamoDB được thiết kế sẵn cho use case này)

---

## 🧪 Lab 3.5 (Nâng Cao): ElastiCache Redis

1. ElastiCache → Create Redis cluster, cùng VPC, node type nhỏ nhất
2. Security Group cho phép port 6379 từ EC2
3. SSH vào EC2, cài redis-cli, test set/get:
```bash
redis-cli -h <redis-endpoint>
SET session:123 "active"
GET session:123
```

---

## ❓ Câu Hỏi Tình Huống Tự Luyện

**Q1:** Ứng dụng đọc dữ liệu rất nhiều nhưng ghi rất ít, đang bị nghẽn ở RDS instance chính. Giải pháp?
> Thêm **Read Replica** để tách traffic đọc ra, giảm tải cho Master. Multi-AZ không giải quyết vấn đề này vì standby không nhận traffic đọc trực tiếp (trừ khi dùng Replica riêng).

**Q2:** Vì sao ASG cần đặt tối thiểu 2 Subnet ở 2 AZ khác nhau thay vì 1 subnet lớn?
> Để chịu được sự cố mất nguyên 1 Availability Zone — đây là nguyên tắc thiết kế "Design for failure" cốt lõi của Well-Architected Framework.

**Q3:** Khi nào chọn DynamoDB thay vì RDS dù dữ liệu có vẻ "quan hệ"?
> Khi cần scale ngang gần như vô hạn với độ trễ thấp ổn định (single-digit millisecond) và có thể thiết kế lại data model theo kiểu key-value/document thay vì JOIN nhiều bảng.

---

## 🧹 Dọn Dẹp Tài Nguyên
- [ ] Xoá ALB, Target Group
- [ ] Xoá Auto Scaling Group (sẽ tự terminate EC2 bên trong)
- [ ] Xoá RDS instance (bỏ tick "Create final snapshot" nếu không cần giữ, để tránh phí snapshot)
- [ ] Xoá Read Replica trước, xoá Master sau
- [ ] Xoá DynamoDB table và ElastiCache cluster

---

## ✅ Checklist Hoàn Thành Giai Đoạn 3
- [ ] ASG tự động scale-out khi CPU vượt ngưỡng, quan sát được bằng mắt
- [ ] Đo được thời gian downtime thực tế khi RDS failover
- [ ] Giải thích được khi nào dùng Read Replica, khi nào dùng ElastiCache
- [ ] Trả lời đúng 3 câu hỏi tình huống

## 🔜 Bước Tiếp Theo
Chuyển sang `04-serverless-container.md` — Giai đoạn 4: Serverless & Container.