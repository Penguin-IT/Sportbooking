import hashlib
import hmac
import json
import os
import time

import requests

MOMO = "https://test-payment.momo.vn/v2/gateway/api"
ZALO = "https://sb-openapi.zalopay.vn/v2"


def env(name):
    return os.environ[name]
def mock_mode():
    """Chạy thử (giả lập Android): không cần khóa MoMo/ZaloPay hay địa chỉ công khai.

    Mặc định là mock khi chưa khai báo khóa cổng thanh toán; đặt
    PAYMENT_MODE=live để bắt buộc dùng cổng thật.
    """
    mode = os.getenv("PAYMENT_MODE")
    if mode:
        return mode == "mock"
    return not (os.getenv("MOMO_PARTNER_CODE") and os.getenv("ZALO_APP_ID"))

def sign(key, text):
    return hmac.new(
        key.encode("utf-8"),
        text.encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()


def momo_signature(data, fields):
    signed = {"accessKey": env("MOMO_ACCESS_KEY"), **data}
    raw = "&".join(f"{key}={signed[key]}" for key in sorted(fields))
    return sign(env("MOMO_SECRET_KEY"), raw)


def post(url, payload):
    response = requests.post(url, json=payload, timeout=20)
    response.raise_for_status()
    return response.json()


def start_checkout(order):
    ref = order["id"]
    amount = order["totalPrice"]

    # Trang thanh toán giả do chính server phục vụ (xem /mock/pay/<ref>).
    if mock_mode():
        public = os.getenv("PUBLIC_URL", "http://10.0.2.2:8080").rstrip("/")
        return f"{public}/mock/pay/{ref}"

    public = env("PUBLIC_URL").rstrip("/")

    if order["method"] == "momo":
        payload = {
            "partnerCode": env("MOMO_PARTNER_CODE"),
            "requestId": ref,
            "orderId": ref,
            "amount": amount,
            "orderInfo": f"Dat san {ref}",
            "redirectUrl": f"{public}/return",
            "ipnUrl": f"{public}/callback/momo",
            "requestType": "captureWallet",
            "extraData": "",
            "lang": "vi",
            "autoCapture": True,
        }
        fields = """
            accessKey amount extraData ipnUrl orderId orderInfo
            partnerCode redirectUrl requestId requestType
        """.split()
        payload["signature"] = momo_signature(payload, fields)
        result = post(f"{MOMO}/create", payload)

        if result.get("resultCode") != 0 or not result.get("payUrl"):
            raise ValueError(result.get("message", "MoMo chưa tạo được giao dịch."))
        return result["payUrl"]

    method = "vietqr" if order["method"] == "bank" else "zalopay_wallet"
    embed = json.dumps({
        "preferred_payment_method": [method],
        "redirecturl": f"{public}/return",
    }, separators=(",", ":"))

    payload = {
        "app_id": int(env("ZALO_APP_ID")),
        "app_user": order["owner"],
        "app_time": int(time.time() * 1000),
        "app_trans_id": order["gatewayRef"],
        "amount": amount,
        "item": "[]",
        "embed_data": embed,
        "bank_code": "",
        "description": f"Dat san {ref}",
        "callback_url": f"{public}/callback/zalo",
        "expire_duration_seconds": 900,
    }
    fields = [
        "app_id", "app_trans_id", "app_user", "amount",
        "app_time", "embed_data", "item",
    ]
    raw = "|".join(str(payload[key]) for key in fields)
    payload["mac"] = sign(env("ZALO_KEY1"), raw)
    result = post(f"{ZALO}/create", payload)

    if result.get("return_code") != 1 or not result.get("order_url"):
        raise ValueError(result.get("return_message", "ZaloPay chưa tạo được giao dịch."))
    return result["order_url"]


def read_momo_callback(body):
    fields = """
        accessKey amount extraData message orderId orderInfo orderType
        partnerCode payType requestId responseTime resultCode transId
    """.split()
    expected = momo_signature(body, fields)
    if not hmac.compare_digest(expected, str(body.get("signature", ""))):
        raise ValueError("Chữ ký MoMo không hợp lệ.")
    if body["partnerCode"] != env("MOMO_PARTNER_CODE"):
        raise ValueError("Sai merchant MoMo.")
    if body["requestId"] != body["orderId"]:
        raise ValueError("Sai mã yêu cầu MoMo.")
    return body["orderId"], int(body["amount"]), int(body["resultCode"])


def read_zalo_callback(body):
    raw = body["data"]
    expected = sign(env("ZALO_KEY2"), raw)
    if not hmac.compare_digest(expected, str(body.get("mac", ""))):
        raise ValueError("Chữ ký ZaloPay không hợp lệ.")
    data = json.loads(raw)
    if str(data["app_id"]) != env("ZALO_APP_ID"):
        raise ValueError("Sai ứng dụng ZaloPay.")
    return data["app_trans_id"], int(data["amount"])