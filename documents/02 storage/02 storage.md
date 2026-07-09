# Giai Đoạn 2: Storage (S3, EBS, EFS)

**Thời gian:** Tuần 3 (5-6 giờ) | **File trước:** `01-compute-network.md`

---

## 🎯 Mục Tiêu

Phân biệt rõ 3 loại lưu trữ chính của AWS và biết chính xác khi nào dùng loại nào — đây là dạng câu hỏi "so sánh dịch vụ" xuất hiện rất nhiều trong SAA-C03.

---

## 📖 Lý Thuyết Cần Nắm

### S3 (Simple Storage Service)
- Là **object storage**, không phải file system — không thể "mount" trực tiếp như ổ đĩa
- **Storage Classes** (xếp theo độ truy cập giảm dần, chi phí lưu trữ giảm dần):
  - `Standard` → truy cập thường xuyên
  - `Standard-IA` / `One Zone-IA` → truy cập ít hơn 1 lần/tháng
  - `Glacier Instant Retrieval` → lưu trữ dài hạn, cần lấy ra ngay lập tức
  - `Glacier Flexible Retrieval` → lấy ra sau vài phút-giờ
  - `Glacier Deep Archive` → rẻ nhất, lấy ra sau 12+ giờ
- **Lifecycle Policy**: tự động chuyển object giữa các storage class theo thời gian
- **Versioning**: giữ lại mọi phiên bản của object, bảo vệ khỏi xoá/ghi đè nhầm
- **Bucket Policy vs IAM Policy**: Bucket Policy gắn vào bucket (resource-based), IAM Policy gắn vào user/role (identity-based)
- **Pre-signed URL**: cấp quyền truy cập tạm thời vào object private mà không cần thay đổi quyền của bucket

### EBS (Elastic Block Store)
- Là **block storage**, gắn 1-1 vào EC2 (trừ `io2 Multi-Attach`), hoạt động như ổ cứng rời
- **Volume types**:
  - `gp3` → general purpose SSD, cân bằng giá/hiệu năng, mặc định nên dùng
  - `io2/io1` → cần IOPS cực cao (database tải nặng)
  - `st1` → throughput cao, giá rẻ, cho dữ liệu lớn tuần tự (big data, log)
  - `sc1` → rẻ nhất, cho dữ liệu truy cập rất ít
- **Snapshot**: bản backup point-in-time của Volume, lưu trên S3 (incremental — chỉ lưu phần thay đổi)
- Volume luôn gắn với **1 Availability Zone cụ thể**, không thể attach xuyên AZ

### EFS (Elastic File System)
- Là **shared file system** dùng chuẩn NFS, có thể mount cùng lúc vào **nhiều EC2** ở nhiều AZ
- Tự động scale dung lượng, không cần chọn size trước
- Chi phí cao hơn EBS nhưng giải quyết được bài toán chia sẻ file giữa nhiều server

### Bảng So Sánh Nhanh
| Tiêu chí | S3 | EBS | EFS |
|---|---|---|---|
| Loại | Object | Block | File (NFS) |
| Gắn vào | Không cần EC2 | 1 EC2 (1 AZ) | Nhiều EC2 (nhiều AZ) |
| Use case | Static file, backup, data lake | OS disk, database volume | Shared content, CMS |

---

## 🧪 Lab 2.1: S3 Static Website Hosting

1. S3 → Create bucket, tên `lab-static-<số ngẫu nhiên>` (tên bucket phải unique toàn cầu)
2. Tắt **Block all public access** (chỉ cho mục đích học — production không nên làm vậy trừ khi thật sự cần public)
3. Upload file `index.html` đơn giản
4. Properties → Static website hosting → Enable, Index document: `index.html`
5. Thêm Bucket Policy:
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "PublicReadGetObject",
    "Effect": "Allow",
    "Principal": "*",
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::lab-static-XXXX/*"
  }]
}
```
6. Truy cập bằng **Bucket website endpoint** (khác với S3 URL thông thường) để xem kết quả

---

## 🧪 Lab 2.2: Versioning & Lifecycle Policy

1. Bật **Versioning** cho bucket
2. Upload file `test.txt`, sửa nội dung rồi upload đè lên → vào tab **Versions** để thấy cả 2 bản
3. Xoá file → quan sát S3 chỉ thêm "delete marker", bản cũ vẫn còn — khôi phục bằng cách xoá delete marker
4. Tạo **Lifecycle Rule**:
   - Chuyển sang `Standard-IA` sau 30 ngày
   - Chuyển sang `Glacier Deep Archive` sau 90 ngày
   - Xoá vĩnh viễn sau 365 ngày

---

## 🧪 Lab 2.3: Pre-signed URL

```bash
aws s3 presign s3://lab-static-XXXX/private-file.txt --expires-in 300
```
- Copy URL trả về, mở trình duyệt trong 5 phút để test truy cập được
- Đợi quá 300 giây, thử lại → sẽ bị từ chối (link hết hạn)

---

## 🧪 Lab 2.4: EBS Volume & Snapshot

### Tạo và mount volume
1. EC2 → Volumes → Create volume (gp3, 8GB, cùng AZ với EC2 ở Giai đoạn 1)
2. Attach vào EC2 đang chạy
3. SSH vào, kiểm tra thiết bị mới:
```bash
lsblk
sudo mkfs -t ext4 /dev/xvdf
sudo mkdir /data
sudo mount /dev/xvdf /data
df -h
```

### Snapshot & Restore
1. EC2 → Volumes → chọn volume vừa tạo → Actions → **Create snapshot**
2. Snapshots → chọn snapshot vừa tạo → Actions → **Create volume from snapshot**
3. Attach volume mới vào 1 EC2 khác (có thể ở AZ khác nếu tạo volume mới ở AZ đó) → mount và kiểm tra dữ liệu còn nguyên

---

## 🧪 Lab 2.5 (Nâng Cao): EFS Chia Sẻ Giữa 2 EC2

1. EFS → Create file system, chọn cùng VPC với `lab-vpc`
2. Đảm bảo Security Group của EFS mount targets cho phép port 2049 (NFS) từ Security Group của EC2
3. SSH vào 2 EC2 khác nhau, mount cùng 1 EFS:
```bash
sudo mount -t efs fs-xxxxxxxx:/ /data
```
4. Ghi file từ EC2 A, đọc từ EC2 B để xác nhận dữ liệu chia sẻ real-time

---

## ❓ Câu Hỏi Tình Huống Tự Luyện

**Q1:** Công ty cần lưu log truy cập, ít khi đọc lại nhưng bắt buộc giữ 7 năm vì quy định pháp lý. Chọn storage class nào?
> `Glacier Deep Archive` — chi phí thấp nhất, phù hợp dữ liệu gần như không bao giờ truy cập nhưng bắt buộc lưu trữ.

**Q2:** Ứng dụng CMS cần 5 EC2 web server cùng đọc/ghi chung 1 thư mục upload ảnh. Chọn gì?
> `EFS` — vì cần shared file system truy cập đồng thời từ nhiều instance ở nhiều AZ, EBS không làm được việc này (trừ khi dùng `io2 Multi-Attach`, nhưng vẫn giới hạn cùng AZ và không phải POSIX file system thật sự).

**Q3:** Vì sao không thể "mount" S3 như ổ đĩa thông thường?
> Vì S3 là object storage, không hỗ trợ các thao tác file system chuẩn (byte-range write ngẫu nhiên, POSIX permissions...) như EBS/EFS.

---

## 🧹 Dọn Dẹp Tài Nguyên
- [ ] Xoá EBS Volume test (không cần giữ, Giai đoạn 3 sẽ tạo volume mới nếu cần)
- [ ] Xoá EFS nếu không dùng tiếp
- [ ] Bucket S3 có thể giữ lại (S3 gần như miễn phí ở mức data nhỏ) nhưng nên bật lại Block Public Access sau khi test xong Lab 2.1

---

## ✅ Checklist Hoàn Thành Giai Đoạn 2
- [ ] Host thành công 1 website tĩnh trên S3
- [ ] Hiểu cơ chế Versioning và Delete Marker
- [ ] Tạo và restore thành công từ EBS Snapshot
- [ ] Giải thích được bảng so sánh S3/EBS/EFS mà không cần nhìn lại
- [ ] Trả lời đúng 3 câu hỏi tình huống

## 🔜 Bước Tiếp Theo
Chuyển sang `03-database-ha.md` — Giai đoạn 3: Database & High Availability.