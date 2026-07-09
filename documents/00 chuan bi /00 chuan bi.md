# Giai Đoạn 0: Chuẩn Bị Môi Trường Học Tập

**Thời gian:** 1 buổi (3-4 giờ) | **Chi phí phát sinh:** $0 nếu làm đúng hướng dẫn

---

## 🎯 Mục Tiêu

Sau giai đoạn này, bạn cần có:
- Một tài khoản AWS an toàn, có cảnh báo chi phí
- Một IAM User riêng để học tập (không dùng Root)
- Bộ công cụ làm việc trên máy cá nhân (CLI, SSH client)
- Hiểu rõ 5 dịch vụ dễ "ăn tiền" nhất để tránh ngay từ đầu

---

## Bước 1: Tạo Tài Khoản AWS Free Tier

1. Truy cập `aws.amazon.com` → **Create an AWS Account**
2. Dùng email cá nhân (không dùng email công ty — tránh xung đột nếu công ty đã có Organization)
3. Nhập thẻ tín dụng (bắt buộc, nhưng sẽ không bị trừ tiền nếu bạn dùng đúng Free Tier)
4. Chọn gói **Basic Support - Free**

> ⚠️ **Lưu ý:** Free Tier áp dụng 12 tháng đầu cho một số dịch vụ (EC2 t2/t3.micro 750h/tháng, S3 5GB, RDS 750h/tháng...). Một số dịch vụ như NAT Gateway, Elastic IP không nằm trong Free Tier — cần đặc biệt cẩn thận (xem Bước 5).

---

## Bước 2: Bảo Mật Root Account Ngay Lập Tức

1. Đăng nhập bằng Root → vào **IAM → Security credentials**
2. Bật **MFA** (dùng app Google Authenticator hoặc Authy trên điện thoại)
3. **Không tạo Access Key cho Root** — đây là nguyên tắc bảo mật số 1 mà đề thi SAA-C03 hay hỏi
4. Đặt tên **Account Alias** dễ nhớ (ví dụ: `hoten-aws-lab`)

---

## Bước 3: Thiết Lập Cảnh Báo Chi Phí (QUAN TRỌNG NHẤT)

### 3.1 AWS Budgets
1. Vào **Billing and Cost Management → Budgets → Create budget**
2. Chọn **Zero spend budget** (cảnh báo ngay khi có bất kỳ chi phí nào phát sinh) — phù hợp nhất cho người mới
3. Tạo thêm 1 budget dạng **Cost budget** với ngưỡng $5 và $10, gửi email cảnh báo ở mức 80% và 100%

### 3.2 Billing Alerts qua CloudWatch
1. Vào **Billing preferences** → bật **"Receive CloudWatch Billing Alerts"**
2. Vào CloudWatch (region `us-east-1` — bắt buộc vì billing metrics chỉ có ở đây) → tạo Alarm cho metric `EstimatedCharges` > $5

### 3.3 Bật Cost Explorer
- Vào **Cost Explorer** → Enable (mất khoảng 24h để có dữ liệu) — sẽ dùng để theo dõi xuyên suốt quá trình học

---

## Bước 4: Tạo IAM User Riêng Để Học Tập

**Vì sao không dùng Root để học hàng ngày?** Đây chính là best practice mà SAA-C03 kiểm tra rất nhiều.

1. IAM → Users → Create user → đặt tên `lab-admin`
2. Attach policy `AdministratorAccess` (tạm thời để dễ học; sau này ở Giai đoạn 5 bạn sẽ học cách giới hạn quyền)
3. Bật **Console access**, đặt mật khẩu mạnh, bật MFA cho user này luôn
4. Tạo **Access Key** cho user này (không phải Root) để dùng cho AWS CLI

---

## Bước 5: Cài Đặt Công Cụ Trên Máy

| Công cụ | Dùng để | Cài đặt |
|---|---|---|
| AWS CLI v2 | Thao tác AWS qua dòng lệnh | `aws configure` sau khi cài, nhập Access Key vừa tạo |
| SSH Client | Kết nối vào EC2 | Termius (đa nền tảng) hoặc Terminal có sẵn (Mac/Linux) hoặc PowerShell (Windows đã có OpenSSH) |
| VS Code | Viết code, script, IaC | Cài thêm extension "AWS Toolkit" |
| jq (tuỳ chọn) | Xử lý JSON output của CLI | `brew install jq` hoặc `apt install jq` |

**Kiểm tra cấu hình đúng chưa:**
```bash
aws sts get-caller-identity
```
Nếu trả về `UserId`, `Account`, `Arn` của user `lab-admin` — bạn đã sẵn sàng.

---

## Bước 6: Chọn Region Cố Định

Chọn 1 region duy nhất để học xuyên suốt (khuyến nghị `ap-southeast-1` - Singapore nếu bạn ở Việt Nam, độ trễ thấp). Việc rải tài nguyên nhiều region sẽ khiến bạn khó quản lý và dễ quên tài nguyên đang chạy ở region khác.

---

## Bước 7: Danh Sách 5 Dịch Vụ Dễ Tốn Tiền Nhất (Học Thuộc Trước Khi Làm Lab)

| # | Dịch vụ | Vì sao nguy hiểm | Cách phòng tránh |
|---|---|---|---|
| 1 | **NAT Gateway** | ~$0.045/giờ + phí data, không có Free Tier | Xoá ngay sau lab liên quan |
| 2 | **Elastic IP** chưa gắn | Tính phí nếu không attach vào instance đang chạy | Release ngay nếu không dùng |
| 3 | **RDS Multi-AZ** | Gấp đôi chi phí Single-AZ | Xoá ngay sau lab, không để qua đêm |
| 4 | **EC2 instance quên tắt** | Free Tier chỉ 750h/tháng cho 1 loại instance | Luôn `stop` hoặc `terminate` sau buổi học |
| 5 | **Data Transfer Out** | Tính theo GB ra Internet | Theo dõi Cost Explorer hàng tuần |

---

## ✅ Checklist Hoàn Thành Giai Đoạn 0

- [ ] Tài khoản AWS đã tạo, MFA bật cho Root
- [ ] Zero-spend Budget + Billing Alarm đã cấu hình
- [ ] IAM User `lab-admin` đã tạo, có MFA, có Access Key
- [ ] AWS CLI đã cài và test thành công bằng `aws sts get-caller-identity`
- [ ] Đã chọn 1 region cố định để học
- [ ] Đã đọc và hiểu bảng 5 dịch vụ dễ tốn tiền

---

## 🔜 Bước Tiếp Theo

Khi hoàn thành checklist trên, chuyển sang file **`01-compute-network.md`** để bắt đầu Giai đoạn 1: VPC & EC2.