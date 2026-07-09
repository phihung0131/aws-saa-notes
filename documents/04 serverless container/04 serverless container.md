# Giai Đoạn 4: Serverless & Container

**Thời gian:** Tuần 6 (6-8 giờ) | **File trước:** `03-database-ha.md`

---

## 🎯 Mục Tiêu

Làm việc với các dịch vụ không cần quản lý máy chủ — xu hướng kiến trúc hiện đại và cũng là phần chiếm tỷ trọng ngày càng tăng trong đề thi SAA-C03 các phiên bản gần đây.

---

## 📖 Lý Thuyết Cần Nắm

### AWS Lambda
- Chạy code theo sự kiện (event-driven), tự động scale, trả tiền theo số lần gọi + thời gian chạy
- **Cold Start**: độ trễ khi Lambda phải khởi tạo môi trường mới (đáng chú ý với runtime nặng như Java)
- **Concurrency**: số lượng Lambda chạy đồng thời; có thể đặt **Reserved Concurrency** để giới hạn hoặc đảm bảo
- **Timeout tối đa**: 15 phút — Lambda **không phù hợp** cho tác vụ chạy dài hoặc liên tục 24/7
- **Layers**: đóng gói thư viện dùng chung giữa nhiều Lambda function

### API Gateway
- **REST API**: đầy đủ tính năng (request validation, API key, usage plan...)
- **HTTP API**: nhẹ hơn, rẻ hơn, độ trễ thấp hơn, phù hợp khi không cần tính năng nâng cao
- **Stage**: môi trường triển khai (dev/prod), có thể có cấu hình throttling riêng

### SQS & SNS
- **SQS (Simple Queue Service)**: hàng đợi message, dùng để **decouple** (tách rời) các thành phần hệ thống
  - `Standard Queue`: throughput cao, at-least-once delivery, thứ tự không đảm bảo
  - `FIFO Queue`: đảm bảo thứ tự và exactly-once, throughput giới hạn hơn
- **SNS (Simple Notification Service)**: mô hình pub/sub, 1 message gửi tới nhiều subscriber cùng lúc (**Fan-out pattern**)

### ECS / ECR / Fargate
- **ECS (Elastic Container Service)**: dịch vụ orchestrate container của AWS
- **Fargate**: launch type serverless cho ECS — không cần quản lý EC2 instance bên dưới
- **ECR (Elastic Container Registry)**: nơi lưu trữ Docker image
- **Task Definition**: bản thiết kế container (image, CPU/memory, port mapping)

---

## 🧪 Lab 4.1: Lambda + S3 Event Trigger

1. Lambda → Create function, runtime Python 3.12
```python
import json

def handler(event, context):
    for record in event['Records']:
        bucket = record['s3']['bucket']['name']
        key = record['s3']['object']['key']
        print(f"File moi upload: {bucket}/{key}")
    return {"statusCode": 200}
```
2. Thêm quyền: Lambda cần Execution Role có quyền `AmazonS3ReadOnlyAccess` (hoặc chỉ đúng bucket cần thiết theo Least Privilege)
3. S3 → bucket ở Giai đoạn 2 → Properties → **Event notifications** → Create:
   - Event type: `PUT`
   - Destination: Lambda function vừa tạo
4. Upload 1 file bất kỳ lên bucket → vào CloudWatch Logs của Lambda để xem log vừa in ra

---

## 🧪 Lab 4.2: API Gateway + Lambda (Serverless REST API)

1. Lambda mới, trả về JSON đơn giản:
```python
def handler(event, context):
    return {
        "statusCode": 200,
        "body": json.dumps({"message": "Xin chao tu Lambda!"})
    }
```
2. API Gateway → Create API → **HTTP API** (nhẹ và nhanh hơn REST API cho use case đơn giản)
3. Route: `GET /hello` → Integration: Lambda vừa tạo
4. Deploy stage `$default`
5. Test:
```bash
curl https://<api-id>.execute-api.<region>.amazonaws.com/hello
```

---

## 🧪 Lab 4.3: SQS Decoupling

1. SQS → Create queue, loại **Standard**, tên `lab-orders-queue`
2. Lambda A (Producer) — gửi message khi có "đơn hàng mới":
```python
import boto3, json
sqs = boto3.client('sqs')
def handler(event, context):
    sqs.send_message(
        QueueUrl='https://sqs.<region>.amazonaws.com/<account-id>/lab-orders-queue',
        MessageBody=json.dumps({"orderId": "123", "status": "new"})
    )
    return {"statusCode": 200}
```
3. Lambda B (Consumer) — thêm SQS làm Trigger, xử lý message:
```python
def handler(event, context):
    for record in event['Records']:
        print(f"Xu ly don hang: {record['body']}")
    return {"statusCode": 200}
```
4. Gọi Lambda A (qua Console Test), quan sát Lambda B tự động được trigger và xử lý message

> 🎯 **Bài học cốt lõi:** nếu Lambda B tạm thời lỗi hoặc quá tải, message vẫn nằm an toàn trong Queue chứ không bị mất — đây chính là giá trị của decoupling.

---

## 🧪 Lab 4.4: SNS Fan-out

1. SNS → Create topic `lab-order-events` (Standard)
2. Tạo 2 SQS Queue: `queue-billing` và `queue-shipping`
3. SNS → Subscriptions → subscribe cả 2 queue vào topic
4. Publish 1 message test từ SNS Console
5. Kiểm tra cả 2 queue đều nhận được message giống nhau (dùng SQS → Send and receive messages → Poll for messages)

---

## 🧪 Lab 4.5 (Nâng Cao): ECS Fargate

1. Viết `Dockerfile` đơn giản (ví dụ app Node.js "Hello World")
2. Build và push image lên ECR:
```bash
aws ecr create-repository --repository-name lab-app
docker build -t lab-app .
docker tag lab-app:latest <account-id>.dkr.ecr.<region>.amazonaws.com/lab-app:latest
aws ecr get-login-password | docker login --username AWS --password-stdin <account-id>.dkr.ecr.<region>.amazonaws.com
docker push <account-id>.dkr.ecr.<region>.amazonaws.com/lab-app:latest
```
3. ECS → Create Cluster (Fargate)
4. Tạo Task Definition trỏ vào image vừa push
5. Chạy Service với 1 Task, gắn vào ALB nếu muốn truy cập qua HTTP

---

## ❓ Câu Hỏi Tình Huống Tự Luyện

**Q1:** Hệ thống xử lý ảnh: người dùng upload ảnh, cần resize thành 3 kích cỡ khác nhau và gửi thông báo cho 2 service khác (analytics + notification). Thiết kế nào phù hợp?
> S3 Event → SNS Topic → Fan-out ra 2-3 SQS Queue riêng cho từng service xử lý độc lập, mỗi service có Lambda riêng consume queue của mình.

**Q2:** Ứng dụng cần chạy 1 job xử lý dữ liệu liên tục trong 2 giờ. Lambda có phù hợp không?
> Không — Lambda giới hạn timeout tối đa 15 phút. Nên dùng ECS Fargate Task hoặc EC2 cho tác vụ chạy dài.

**Q3:** Khi nào bắt buộc phải dùng SQS FIFO thay vì Standard?
> Khi thứ tự xử lý message có ý nghĩa nghiệp vụ quan trọng (ví dụ: xử lý giao dịch tài chính phải đúng thứ tự) và cần đảm bảo exactly-once, chấp nhận đánh đổi throughput thấp hơn Standard.

---

## 🧹 Dọn Dẹp Tài Nguyên
- [ ] Xoá S3 Event Notification nếu không cần nữa
- [ ] Xoá các Lambda function test
- [ ] Xoá API Gateway
- [ ] Xoá SQS Queue, SNS Topic
- [ ] Xoá ECS Service → Cluster → ECR repository (image lưu trên ECR vẫn tính phí storage nhỏ nếu không xoá)

---

## ✅ Checklist Hoàn Thành Giai Đoạn 4
- [ ] Lambda tự động trigger khi upload file lên S3
- [ ] Gọi thành công REST API qua API Gateway + Lambda
- [ ] Hiểu và demo được cơ chế decoupling qua SQS
- [ ] Demo được Fan-out pattern qua SNS
- [ ] Trả lời đúng 3 câu hỏi tình huống

## 🔜 Bước Tiếp Theo
Chuyển sang `05-security-monitoring-cost.md` — Giai đoạn 5: Security, Monitoring & Cost.