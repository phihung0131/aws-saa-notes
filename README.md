# AWS SAA-C03 Study Notes

Tài liệu tự học và lab để thi AWS Certified Solutions Architect Associate (SAA-C03).

## Nội dung

Thư mục `documents/`:

| Phần | Chủ đề |
|---|---|
| 00 | Chuẩn bị, lab EC2 và VPC |
| 01 | Compute, network |
| 02 | Storage |
| 03 | Database, high availability |
| 04 | Serverless, container |
| 05 | Security, monitoring, cost |
| 06 | Migration, disaster recovery |
| 07 | Infrastructure as Code |
| 08 | Ôn luyện thi |

## Dọn tài nguyên sau khi lab

- `check-resource.sh`: liệt kê tài nguyên còn chạy (EC2, EBS, NAT, RDS)
- `clean-resource.sh`: xóa tài nguyên bằng [aws-nuke](https://github.com/ekristen/aws-nuke), cấu hình trong `nuke-config.yml`

> **Cẩn thận:** `clean-resource.sh` xóa thật (`--no-dry-run`) và không khôi phục được. Hãy sửa account ID trong `nuke-config.yml`, và chỉ chạy trên tài khoản dùng để học.

File nén aws-nuke và `LICENSE` trong repo thuộc dự án [ekristen/aws-nuke](https://github.com/ekristen/aws-nuke).
