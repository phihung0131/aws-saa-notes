# Giai Đoạn 6: Migration, Disaster Recovery & Multi-account

**Thời gian:** Tuần 8 (5-6 giờ) | **File trước:** `05-security-monitoring-cost.md`

---

## 🎯 Mục Tiêu

Hiểu cách thiết kế hệ thống phục hồi sau thảm hoạ (Disaster Recovery) theo đúng ngân sách và yêu cầu nghiệp vụ, cũng như cách tổ chức nhiều tài khoản AWS an toàn — phần này hay xuất hiện trong câu hỏi dạng "chọn chiến lược phù hợp nhất với chi phí X, thời gian Y".

---

## 📖 Lý Thuyết Cần Nắm

### Hai chỉ số cốt lõi của DR
- **RTO (Recovery Time Objective)**: hệ thống được phục hồi trong bao lâu sau sự cố
- **RPO (Recovery Point Objective)**: chấp nhận mất tối đa bao nhiêu dữ liệu (tính theo thời gian) trước sự cố

### 4 Chiến Lược DR (chi phí tăng dần, RTO/RPO giảm dần)
| Chiến lược | Mô tả | RTO | Chi phí |
|---|---|---|---|
| **Backup & Restore** | Chỉ lưu backup, khi có sự cố mới dựng lại toàn bộ hạ tầng | Vài giờ | Thấp nhất |
| **Pilot Light** | Giữ sẵn phần lõi (database) chạy ở region DR, phần compute tắt sẵn | Vài chục phút | Trung bình thấp |
| **Warm Standby** | Chạy sẵn phiên bản thu nhỏ đầy đủ ở region DR, scale lên khi cần | Vài phút | Trung bình cao |
| **Multi-site Active-Active** | Chạy full tải song song ở 2+ region cùng lúc | Gần như 0 | Cao nhất |

### AWS Organizations
- Quản lý **nhiều account** dưới 1 Management Account
- **SCP (Service Control Policy)**: giới hạn quyền tối đa cho toàn bộ account trong 1 OU (Organizational Unit) — tương tự Permission Boundary nhưng áp dụng cấp account, không phải cấp User/Role
- **Consolidated Billing**: gộp hoá đơn của nhiều account, được hưởng chung Volume Discount

### Route 53 Routing Policies
- **Simple**: 1 domain trỏ 1 record
- **Weighted**: chia traffic theo tỷ lệ phần trăm (A/B testing, canary release)
- **Latency-based**: trỏ user tới region có độ trễ thấp nhất
- **Failover**: chính/phụ, tự chuyển khi Health Check báo lỗi
- **Geolocation**: route theo vị trí địa lý người dùng (tuân thủ pháp lý theo quốc gia)
- **Geoproximity**: route theo khoảng cách địa lý, có thể "bias" để dồn traffic

### Migration Tools (khái niệm, không cần lab thật)
- **AWS DMS (Database Migration Service)**: migrate database với downtime tối thiểu, hỗ trợ cả homogeneous (MySQL→MySQL) và heterogeneous (Oracle→PostgreSQL, cần thêm Schema Conversion Tool)
- **AWS Snowball/Snowball Edge**: thiết bị vật lý để chuyển dữ liệu khối lượng lớn (TB-PB) khi đường truyền Internet quá chậm hoặc tốn kém

---

## 🧪 Lab 6.1: Route 53 Failover Routing

1. Route 53 → Hosted Zone → tạo (nếu chưa có domain thật, có thể dùng subdomain miễn phí hoặc chỉ demo cấu hình mà không cần domain thật hoạt động)
2. Tạo **Health Check** trỏ vào Public IP của EC2 chính (Giai đoạn 1), path `/`
3. Tạo 2 Record cùng tên:
   - Record A (Primary): trỏ EC2 chính, Routing Policy = Failover, Failover type = Primary, gắn Health Check
   - Record B (Secondary): trỏ EC2 phụ (dựng thêm 1 EC2 Nginx đơn giản), Failover type = Secondary
4. Test: Stop EC2 chính → đợi Health Check phát hiện (vài chục giây - vài phút tuỳ cấu hình) → DNS query sẽ trả về IP của EC2 phụ

---

## 🧪 Lab 6.2: Route 53 Weighted Routing (Bonus)

1. Tạo 2 record cùng tên, cùng Routing Policy = Weighted
2. Đặt Weight 80/20 giữa 2 EC2 khác nhau
3. Query DNS nhiều lần (`dig` hoặc `nslookup`) để quan sát tỷ lệ trả về gần đúng 80/20 — mô phỏng Canary Release

---

## 🧪 Lab 6.3: AWS DMS (Nếu Có Thời Gian, Có Thể Chỉ Xem Demo)

1. Tạo 2 RDS MySQL nhỏ: Source và Target
2. DMS → Create replication instance
3. Tạo Source Endpoint và Target Endpoint trỏ vào 2 RDS
4. Tạo Migration Task, chọn **Full load + CDC** (Change Data Capture) để vừa copy dữ liệu hiện có vừa đồng bộ thay đổi tiếp theo
5. Insert thêm dữ liệu vào Source sau khi task chạy → quan sát Target tự động cập nhật theo

---

## 🧪 Lab 6.4: AWS Organizations & SCP (Nếu Có Điều Kiện Tạo Thêm Account)

1. Organizations → Create Organization (từ Management Account)
2. Add thêm 1 account con (hoặc dùng tính năng invite nếu đã có account khác)
3. Tạo SCP chặn toàn bộ action ở region ngoài `ap-southeast-1`:
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Deny",
    "NotAction": ["iam:*", "organizations:*", "route53:*", "support:*"],
    "Resource": "*",
    "Condition": {
      "StringNotEquals": {"aws:RequestedRegion": "ap-southeast-1"}
    }
  }]
}
```
4. Attach SCP vào OU chứa account con, thử tạo resource ở region khác → sẽ bị Deny dù IAM Policy của user cho phép

> 🎯 **Lưu ý quan trọng:** SCP không **cấp** quyền, chỉ **giới hạn** quyền tối đa — account vẫn cần IAM Policy thực sự cho phép hành động đó.

---

## ❓ Câu Hỏi Tình Huống Tự Luyện

**Q1:** Công ty startup ngân sách hạn hẹp, chấp nhận downtime vài giờ khi có sự cố region, chỉ cần đảm bảo không mất dữ liệu quá 1 ngày. Chọn chiến lược DR nào?
> **Backup & Restore** — RTO vài giờ và RPO 1 ngày phù hợp với chiến lược rẻ nhất, không cần duy trì hạ tầng song song.

**Q2:** Ngân hàng yêu cầu RTO gần như bằng 0 cho hệ thống giao dịch lõi. Chọn chiến lược nào?
> **Multi-site Active-Active** — dù chi phí cao nhất nhưng đáp ứng được yêu cầu gần như không downtime.

**Q3:** Muốn đảm bảo mọi account trong công ty, dù ai là admin, cũng không thể tắt CloudTrail. Cách nào hiệu quả nhất ở quy mô tổ chức?
> Dùng **SCP** ở cấp Organizations Deny action `cloudtrail:StopLogging` và `cloudtrail:DeleteTrail` cho toàn bộ OU — hiệu quả hơn nhiều so với dựa vào IAM Policy từng account riêng lẻ.

---

## 🧹 Dọn Dẹp Tài Nguyên
- [ ] Xoá Health Check, Record Route 53 test
- [ ] Xoá DMS replication instance (tính phí theo giờ dù không chạy task)
- [ ] Xoá 2 RDS test dùng cho DMS
- [ ] Nếu tạo account con để test Organizations, cân nhắc giữ lại cho việc học tiếp hoặc đóng account theo đúng quy trình AWS

---

## ✅ Checklist Hoàn Thành Giai Đoạn 6
- [ ] Demo thành công Route 53 Failover khi tắt server chính
- [ ] Giải thích được bảng 4 chiến lược DR theo RTO/RPO/chi phí
- [ ] Hiểu sự khác biệt giữa SCP và IAM Policy/Permission Boundary
- [ ] Trả lời đúng 3 câu hỏi tình huống

## 🔜 Bước Tiếp Theo
Chuyển sang `07-infrastructure-as-code.md` — Giai đoạn 7: Infrastructure as Code.