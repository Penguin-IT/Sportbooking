import base64
import html
import json
import os
import re
import secrets
import sqlite3
import time
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from pathlib import Path
import firebase_admin
from firebase_admin import auth as firebase_auth
from firebase_admin import exceptions as firebase_errors
from google.auth.exceptions import GoogleAuthError
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token

import requests
from flask import Flask, abort, jsonify, request, send_from_directory
from werkzeug.exceptions import HTTPException

from gateways import mock_mode, read_momo_callback, read_zalo_callback, start_checkout

app = Flask(__name__)
PROJECT_ID = os.getenv("GOOGLE_CLOUD_PROJECT", "sportbooking-nhat-48216")
HAS_SERVICE_ACCOUNT = bool(os.getenv("GOOGLE_APPLICATION_CREDENTIALS"))
firebase_app = firebase_admin.initialize_app() if HAS_SERVICE_ACCOUNT else None
app.config["MAX_CONTENT_LENGTH"] = 5 * 1024 * 1024  

DB = os.getenv("BOOKING_DB", str(Path(__file__).with_name("booking_api.sqlite3")))
UPLOAD_DIR = Path(__file__).with_name("uploads")
UPLOAD_DIR.mkdir(exist_ok=True)
VN = timezone(timedelta(hours=7))
EXTRAS = {"Nước suối (1 chai)": 10000, "Khăn thể thao (1 chiếc)": 15000}
HOURS = {6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 21}
LUNCH_HOUR = 12  
WAIT = "Chờ thanh toán"
REVIEW = "Chờ xác nhận"
APPROVED = "Đã xác nhận"
CANCELLED = "Đã hủy"



@contextmanager
def database():
    db = sqlite3.connect(DB, timeout=30)
    db.row_factory = sqlite3.Row
    try:
        db.execute("BEGIN IMMEDIATE")
        yield db
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def now_vn():
    return datetime.now(VN)


def stamp():
    return now_vn().replace(tzinfo=None).isoformat()


SEED_VENUES = [
    ("venue_001", "Sân bóng đá Thành Công", "100 Thành Thái, Quận 10, TP.HCM", "Bóng đá",
     "Sân 5 người", 3, 350000, 4.8,
     "Cụm sân bóng cỏ nhân tạo 5 người tại trung tâm Quận 10, phù hợp giao hữu và đội nhóm.",
     ["Bãi giữ xe", "Phòng thay đồ", "Nhà vệ sinh", "Khu vực nghỉ ngơi"],
     10.7731, 106.6675,
     "https://images.unsplash.com/photo-1575361204480-aadea25e6e68?auto=format&fit=crop&w=900&q=80"),
    ("venue_006", "Sân bóng đá Chảo Lửa", "30 Phan Thúc Duyện, P.4, Q. Tân Bình, TP.HCM", "Bóng đá",
     "Sân 5 người", 8, 320000, 4.7,
     "Cụm sân bóng 5 người nổi tiếng khu vực Tân Bình, cỏ nhân tạo dày, đèn LED thi đấu ban đêm.",
     ["Bãi giữ xe rộng", "Căng tin", "Phòng thay đồ", "Cho thuê áo tập"],
     10.8035, 106.6612,
     "https://images.unsplash.com/photo-1529900748604-07564a03e7a6?auto=format&fit=crop&w=900&q=80"),
    ("venue_007", "Sân bóng đá K334", "119 Trần Văn Dư, P.13, Q. Tân Bình, TP.HCM", "Bóng đá",
     "Sân 5 người", 6, 300000, 4.6,
     "Mặt cỏ nhân tạo êm, lưới chắn cao, rất được sinh viên và dân văn phòng khu Cộng Hòa ưa chuộng.",
     ["Bãi giữ xe", "Nước uống", "Phòng tắm", "Wifi miễn phí"],
     10.8031, 106.6478,
     "https://images.unsplash.com/photo-1459865264687-595d652de67e?auto=format&fit=crop&w=900&q=80"),
    ("venue_008", "Sân bóng đá 367", "168A Hoàng Hoa Thám, P.12, Q. Tân Bình, TP.HCM", "Bóng đá",
     "Sân 5 người", 6, 310000, 4.5,
     "Cụm sân mini 5 người thoáng mát, có chỗ đậu ô tô và khu vực ngồi xem bóng rộng rãi.",
     ["Bãi đỗ ô tô", "Căng tin", "Nhà vệ sinh", "Đèn cao áp"],
     10.7998, 106.6494,
     "https://images.unsplash.com/photo-1518604666860-9ed391f76460?auto=format&fit=crop&w=900&q=80"),
    ("venue_009", "Sân bóng đá D36", "Hẻm 158 Hoàng Hoa Thám, P.12, Q. Tân Bình, TP.HCM", "Bóng đá",
     "Sân 5 người", 4, 290000, 4.5,
     "Sân 5 người giá hợp lý, thoát nước nhanh sau mưa, phục vụ đặt giờ cố định và vãng lai.",
     ["Bãi giữ xe", "Nước suối", "Phòng thay đồ"],
     10.7992, 106.6487,
     "https://images.unsplash.com/photo-1551958219-acbc608c6377?auto=format&fit=crop&w=900&q=80"),
    ("venue_010", "Sân bóng đá Tao Đàn", "1 Huyền Trân Công Chúa, P. Bến Thành, Q.1, TP.HCM", "Bóng đá",
     "Sân 5 người", 4, 420000, 4.8,
     "Cụm sân bóng nằm trong công viên Tao Đàn Quận 1, không gian xanh mát ngay trung tâm thành phố.",
     ["Bãi giữ xe", "Phòng thay đồ", "Căng tin", "Trọng tài"],
     10.7745, 106.6926,
     "https://images.unsplash.com/photo-1574629810360-7efbbe195018?auto=format&fit=crop&w=900&q=80"),
    ("venue_011", "Sân bóng đá Phú Thọ", "219 Lý Thường Kiệt, P.15, Q.11, TP.HCM", "Bóng đá",
     "Sân 7 người", 4, 480000, 4.7,
     "Cụm sân bóng 7 người chuẩn thi đấu phong trào tại Trung tâm TDTT Phú Thọ.",
     ["Bãi đỗ ô tô", "Khán đài", "Phòng thay đồ", "Căng tin"],
     10.7689, 106.6579,
     "https://images.unsplash.com/photo-1517466787929-bc90951d0974?auto=format&fit=crop&w=900&q=80"),

   
    ("venue_002", "CLB Cầu Lông Hoàng Văn Thụ", "202B Hoàng Văn Thụ, P.9, Q. Phú Nhuận, TP.HCM", "Cầu lông",
     "Sân trong nhà", 6, 95000, 4.7,
     "Cụm sân cầu lông thảm PVC tiêu chuẩn, trần cao thoáng mát, đèn không chói mắt.",
     ["Bãi giữ xe", "Phòng thay đồ", "Nước uống", "Bán cầu & vợt"],
     10.7997, 106.6746,
     "https://images.unsplash.com/photo-1626224583764-f87db24ac4ea?auto=format&fit=crop&w=900&q=80"),
    ("venue_012", "Sân cầu lông Ánh Dương", "131 Lạc Long Quân, Q.11, TP.HCM", "Cầu lông",
     "Sân thảm tiêu chuẩn", 8, 100000, 4.8,
     "8 sân cầu lông mặt thảm độ bám tốt, trần cao, có khu ghế nghỉ và nước nóng.",
     ["Bãi đỗ ô tô", "6 nhà vệ sinh nước nóng", "Nước uống", "Ghế nghỉ rộng"],
     10.7618, 106.6456,
     "https://images.unsplash.com/photo-1613918431703-aa50889e3be8?auto=format&fit=crop&w=900&q=80"),
    ("venue_013", "CLB Cầu Lông Nơ Trang Long", "327 Nơ Trang Long, P.13, Q. Bình Thạnh, TP.HCM", "Cầu lông",
     "Sân trong nhà", 6, 90000, 4.6,
     "Địa điểm giao lưu cầu lông quen thuộc khu Bình Thạnh, hỗ trợ đánh vãng lai và cố định tháng.",
     ["Bãi giữ xe", "Quầy nước", "Phòng thay đồ"],
     10.8165, 106.7011,
     "https://images.unsplash.com/photo-1599474924187-334a4ae5bd3c?auto=format&fit=crop&w=900&q=80"),

 
    ("venue_003", "CLB Tennis Lan Anh", "291 Cách Mạng Tháng 8, P.12, Q.10, TP.HCM", "Tennis",
     "Mặt sân cứng tiêu chuẩn", 4, 220000, 4.9,
     "Cụm sân tennis nổi tiếng tại Quận 10, đèn chiếu sáng chuẩn thi đấu và dịch vụ nhặt bóng.",
     ["Bãi đỗ ô tô", "Căng tin", "Tắm nước nóng", "Trọng tài"],
     10.7790, 106.6787,
     "https://images.unsplash.com/photo-1554068865-24cecd4e34b8?auto=format&fit=crop&w=900&q=80"),
    ("venue_014", "CLB Tennis Hoàng Thành Trung", "141 Trần Não, TP. Thủ Đức, TP.HCM", "Tennis",
     "Sân ngoài trời có đèn", 4, 240000, 4.7,
     "Mặt sân cứng mới sơn lại, không gian rộng thoáng khu Thảo Điền - Trần Não.",
     ["Bãi đỗ ô tô", "Quầy cafe", "Phòng thay đồ"],
     10.7909, 106.7308,
     "https://images.unsplash.com/photo-1595435934249-5df7ed86e1c0?auto=format&fit=crop&w=900&q=80"),

    
    ("venue_004", "Sân Bóng Rổ Phan Đình Phùng", "8 Võ Văn Tần, P. Võ Thị Sáu, Q.3, TP.HCM", "Bóng rổ",
     "Sân sàn gỗ trong nhà", 2, 280000, 4.7,
     "Sân bóng rổ tiêu chuẩn ngay trung tâm Quận 3, sàn bám tốt và trụ rổ chuẩn thi đấu.",
     ["Bóng thi đấu", "Bãi giữ xe", "Khán đài mini", "Nước uống"],
     10.7805, 106.6939,
     "https://images.unsplash.com/photo-1504450758481-7338eba7524a?auto=format&fit=crop&w=900&q=80"),
    ("venue_015", "Trung tâm TDTT Bình Thạnh", "Số 8 Phan Đăng Lưu, P.14, Q. Bình Thạnh, TP.HCM", "Bóng rổ",
     "Sân trong nhà", 2, 250000, 4.6,
     "Không gian tập luyện bóng rổ thoáng mát, có phòng thay đồ và bãi giữ xe rộng.",
     ["Bãi giữ xe", "Phòng thay đồ", "Cho thuê bóng"],
     10.8038, 106.6976,
     "https://images.unsplash.com/photo-1546519638-68e109498ffc?auto=format&fit=crop&w=900&q=80"),

   
    ("venue_005", "Pickleball Hoàng Thành Trung", "141 Trần Não, TP. Thủ Đức, TP.HCM", "Pickleball",
     "Sân ngoài trời có mái che", 6, 160000, 4.8,
     "Cụm 6 sân Pickleball có mái che thông thoáng, cho thuê vợt và bóng đạt chuẩn.",
     ["Cho thuê vợt", "Bãi đỗ ô tô", "Quầy cafe"],
     10.7912, 106.7311,
     "https://images.unsplash.com/photo-1686721135036-b62d8b4b5f9e?auto=format&fit=crop&w=900&q=80"),
    ("venue_016", "Court One Pickleball Club", "76 Lê Lai, P. Bến Thành, Q.1, TP.HCM", "Pickleball",
     "Sân tiêu chuẩn quốc tế", 4, 220000, 4.9,
     "Cụm sân Pickleball cao cấp ngay trung tâm Quận 1, mặt sân chuẩn thi đấu, phục vụ xuyên tối.",
     ["Cho thuê vợt", "Phòng tắm", "Bãi đỗ ô tô", "Nước uống"],
     10.7709, 106.6947,
     "https://images.unsplash.com/photo-1710772074056-7f7c9b6e6d1c?auto=format&fit=crop&w=900&q=80"),
]


def setup():
    with database() as db:
        db.execute("""CREATE TABLE IF NOT EXISTS orders (
            id TEXT PRIMARY KEY, owner TEXT NOT NULL, venueId TEXT NOT NULL,
            court INTEGER NOT NULL, bookingDate TEXT NOT NULL, startTime TEXT NOT NULL,
            durationHours INTEGER NOT NULL, totalPrice INTEGER NOT NULL,
            createdAt TEXT NOT NULL, services TEXT NOT NULL, coupon TEXT NOT NULL,
            method TEXT NOT NULL, gatewayRef TEXT NOT NULL UNIQUE,
            payment TEXT NOT NULL, status TEXT NOT NULL, expiry INTEGER NOT NULL,
            url TEXT NOT NULL DEFAULT '')""")
        columns = {r["name"] for r in db.execute("PRAGMA table_info(orders)")}
        if "discount" not in columns:
            db.execute("ALTER TABLE orders ADD COLUMN discount INTEGER NOT NULL DEFAULT 0")
        db.execute("""CREATE INDEX IF NOT EXISTS court_calendar
                      ON orders(venueId, court, bookingDate, status)""")

        db.execute("""CREATE TABLE IF NOT EXISTS venues (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, address TEXT NOT NULL,
            sport TEXT NOT NULL, courtType TEXT NOT NULL, courtCount INTEGER NOT NULL,
            pricePerHour INTEGER NOT NULL, rating REAL NOT NULL DEFAULT 4.8,
            description TEXT NOT NULL DEFAULT '', amenities TEXT NOT NULL DEFAULT '[]',
            active INTEGER NOT NULL DEFAULT 1,
            latitude REAL NOT NULL DEFAULT 10.7769,
            longitude REAL NOT NULL DEFAULT 106.7009,
            imageUrl TEXT NOT NULL DEFAULT '',
            ownerId TEXT NOT NULL DEFAULT '',
            approvalStatus TEXT NOT NULL DEFAULT 'approved')""")
        vcols = {r["name"] for r in db.execute("PRAGMA table_info(venues)")}
        if "latitude" not in vcols:
            db.execute("ALTER TABLE venues ADD COLUMN latitude REAL NOT NULL DEFAULT 10.7769")
        if "longitude" not in vcols:
            db.execute("ALTER TABLE venues ADD COLUMN longitude REAL NOT NULL DEFAULT 106.7009")
        if "imageUrl" not in vcols:
            db.execute("ALTER TABLE venues ADD COLUMN imageUrl TEXT NOT NULL DEFAULT ''")
        if "ownerId" not in vcols:
            db.execute("ALTER TABLE venues ADD COLUMN ownerId TEXT NOT NULL DEFAULT ''")
        if "approvalStatus" not in vcols:
            db.execute("ALTER TABLE venues ADD COLUMN approvalStatus TEXT NOT NULL DEFAULT 'approved'")

        db.execute("""CREATE TABLE IF NOT EXISTS users (
            id TEXT PRIMARY KEY, email TEXT NOT NULL DEFAULT '',
            role TEXT NOT NULL DEFAULT 'customer')""")
        ucols = {r["name"] for r in db.execute("PRAGMA table_info(users)")}
        if "role" not in ucols:
            db.execute("ALTER TABLE users ADD COLUMN role TEXT NOT NULL DEFAULT 'customer'")

        db.execute("""CREATE TABLE IF NOT EXISTS coupons (
            code TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
            percent INTEGER NOT NULL, maxDiscount INTEGER NOT NULL,
            minOrder INTEGER NOT NULL DEFAULT 0, expires TEXT NOT NULL,
            active INTEGER NOT NULL DEFAULT 1, audience TEXT NOT NULL DEFAULT 'selected',
            perUser INTEGER NOT NULL DEFAULT 1)""")
        db.execute("""CREATE TABLE IF NOT EXISTS user_coupons (
            code TEXT NOT NULL, owner TEXT NOT NULL, maxUses INTEGER NOT NULL,
            used INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (code, owner))""")
        db.execute("""CREATE TABLE IF NOT EXISTS notifications (
            id INTEGER PRIMARY KEY AUTOINCREMENT, owner TEXT NOT NULL,
            title TEXT NOT NULL, body TEXT NOT NULL, createdAt TEXT NOT NULL,
            isRead INTEGER NOT NULL DEFAULT 0, orderId TEXT NOT NULL DEFAULT '')""")
        db.execute("""CREATE INDEX IF NOT EXISTS notif_owner
                      ON notifications(owner, id)""")

        if db.execute("SELECT COUNT(*) FROM venues").fetchone()[0] == 0:
            for v in SEED_VENUES:
                db.execute("""INSERT OR IGNORE INTO venues(id,name,address,sport,courtType,
                courtCount,pricePerHour,rating,description,amenities,
                latitude,longitude,imageUrl,ownerId,approvalStatus)
                VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,'','approved')""",
                       (*v[:9], json.dumps(v[9], ensure_ascii=False), v[10], v[11], v[12]))
        else:
            for v in SEED_VENUES:
                db.execute("""UPDATE venues
                              SET latitude=?, longitude=?,
                                  imageUrl=CASE WHEN imageUrl='' THEN ? ELSE imageUrl END
                              WHERE id=? AND latitude=10.7769 AND longitude=106.7009""",
                           (v[10], v[11], v[12], v[0]))

        if db.execute("SELECT COUNT(*) FROM coupons").fetchone()[0] == 0:
            today = now_vn().date()
            db.execute("""INSERT INTO coupons VALUES(?,?,?,?,?,?,?,1,'all',?)""", (
                "CHAOBANMOI", "Chào bạn mới", "Giảm 20% tiền thuê sân, tối đa 50.000đ.",
                20, 50000, 100000, (today + timedelta(days=60)).isoformat(), 1))
            db.execute("""INSERT INTO coupons VALUES(?,?,?,?,?,?,?,1,'all',?)""", (
                "CUOITUAN", "Ưu đãi cuối tuần", "Giảm 10% tiền thuê sân, tối đa 40.000đ.",
                10, 40000, 200000, (today + timedelta(days=30)).isoformat(), 2))


setup()


# ------------------------------------------------------------------- errors
@app.errorhandler(HTTPException)
def http_error(error):
    return jsonify(error=error.description), error.code


@app.errorhandler(ValueError)
@app.errorhandler(KeyError)
@app.errorhandler(TypeError)
def invalid(error):
    app.logger.exception("Lỗi khi xử lý %s tại %s", request.path, __file__)
    return jsonify(error=f"Dữ liệu hoặc cấu hình không hợp lệ: {error}"), 400


@app.errorhandler(requests.RequestException)
def unavailable(error):
    return jsonify(error="Chưa kết nối được dịch vụ. Hãy kiểm tra lại đơn."), 502


# ----------------------------------------------------------------- identity
def identity():
    header = request.headers.get("Authorization", "")
    scheme, _, token = header.partition(" ")

    if scheme.lower() != "bearer" or not token.strip():
        abort(401, "Bạn cần đăng nhập.")

    try:
        if HAS_SERVICE_ACCOUNT and firebase_app is not None:
            claims = firebase_auth.verify_id_token(
                token.strip(),
                app=firebase_app,
                check_revoked=True,
            )
        else:
            claims = google_id_token.verify_firebase_token(
                token.strip(),
                google_requests.Request(),
                audience=PROJECT_ID,
            )
    except firebase_auth.CertificateFetchError:
        abort(503, "Máy chủ chưa lấy được chứng chỉ Firebase.")
    except (
        ValueError,
        firebase_auth.InvalidIdTokenError,
        firebase_auth.RevokedIdTokenError,
        firebase_auth.UserDisabledError,
        firebase_auth.UserNotFoundError,
    ):
        abort(401, "Phiên đăng nhập không hợp lệ. Hãy đăng nhập lại.")
    except (firebase_errors.FirebaseError, GoogleAuthError):
        app.logger.exception("Không xác thực được với Firebase Admin")
        abort(503, "Máy chủ chưa xác thực được với Firebase.")

    if claims.get("email_verified") is not True:
        abort(403, "Bạn cần xác nhận email trước khi sử dụng ứng dụng.")

    uid = claims.get("uid") or claims.get("user_id") or claims["sub"]
    claim_role = claims.get("sport_role") or ""
    email = (claims.get("email") or "").strip()
    return uid, claim_role, email


DEMO_OWNER_EMAIL = os.getenv("DEMO_OWNER_EMAIL", "chusan@gmail.com").strip().lower()
DEMO_OWNER_VENUES = ("venue_001", "venue_002", "venue_006")


def resolve_role(db, uid, claim_role, email):
    row = db.execute("SELECT role FROM users WHERE id=?", (uid,)).fetchone()
    is_demo_owner = bool(DEMO_OWNER_EMAIL and email.lower() == DEMO_OWNER_EMAIL)

    if claim_role == "admin":
        role = "admin"
    elif claim_role == "owner" or is_demo_owner:
        role = "owner"
    elif row and row["role"] in ("admin", "owner", "customer"):
        role = row["role"]
    else:
        role = "customer"

    db.execute("""INSERT INTO users(id, email, role) VALUES(?, ?, ?)
                  ON CONFLICT(id) DO UPDATE SET
                    email = CASE WHEN excluded.email<>'' THEN excluded.email ELSE users.email END,
                    role = CASE WHEN ? IN ('admin', 'owner') OR ? = 1 THEN ? ELSE users.role END""",
               (uid, email, role, claim_role, 1 if is_demo_owner else 0, role))

    if is_demo_owner:
        placeholders = ",".join("?" for _ in DEMO_OWNER_VENUES)
        db.execute(
            f"UPDATE venues SET ownerId=? WHERE id IN ({placeholders}) AND ownerId=''",
            (uid, *DEMO_OWNER_VENUES),
        )
    return role


# ------------------------------------------------------------------ helpers
def notify(db, owner, title, body, order_id=""):
    db.execute("""INSERT INTO notifications(owner,title,body,createdAt,orderId)
                  VALUES(?,?,?,?,?)""", (owner, title, body, stamp(), order_id))


def order_label(db, row):
    venue = db.execute("SELECT name FROM venues WHERE id=?", (row["venueId"],)).fetchone()
    name = venue["name"] if venue else row["venueId"]
    y, m, d = row["bookingDate"].split("-")
    end = int(row["startTime"][:2]) + row["durationHours"]
    return f"{name} · Sân {row['court']} · {d}/{m}/{y} {row['startTime']}-{end:02}:00"


def release_coupon(db, row):
    if row["coupon"]:
        db.execute("""UPDATE user_coupons SET used = MAX(used - 1, 0)
                      WHERE code=? AND owner=?""", (row["coupon"], row["owner"]))


def expire(db):
    rows = db.execute("""SELECT * FROM orders
                         WHERE payment='pending' AND expiry <= ?""",
                      (int(time.time()),)).fetchall()
    for row in rows:
        db.execute("UPDATE orders SET payment='expired', status=? WHERE id=?",
                   (CANCELLED, row["id"]))
        release_coupon(db, row)
        notify(db, row["owner"], "Đơn đặt sân đã hết hạn thanh toán",
               f"{order_label(db, row)} đã bị hủy vì quá 15 phút chưa thanh toán.",
               row["id"])


def get_order(db, ref):
    row = db.execute("SELECT * FROM orders WHERE id=?", (ref,)).fetchone()
    if row is None:
        abort(404, "Không tìm thấy đơn.")
    return dict(row)


def public_row(row):
    data = {key: row[key] for key in (
        "id", "venueId", "court", "bookingDate", "startTime", "durationHours",
        "totalPrice", "discount", "createdAt", "services", "coupon", "method",
        "payment", "status",
    )}
    if "customerEmail" in row.keys():
        data["customerEmail"] = row["customerEmail"] or ""
    return data


def venue_json(row):
    data = dict(row)
    data["amenities"] = json.loads(data["amenities"])
    data["active"] = bool(data["active"])
    data["latitude"] = float(data.get("latitude") or 10.7769)
    data["longitude"] = float(data.get("longitude") or 106.7009)
    data["imageUrl"] = data.get("imageUrl") or ""
    data["ownerId"] = data.get("ownerId") or ""
    data["ownerEmail"] = data.get("ownerEmail") or ""
    data["approvalStatus"] = data.get("approvalStatus") or "approved"
    return data


def require_admin(role):
    if role != "admin":
        abort(403, "Chỉ quản trị viên hệ thống được thực hiện thao tác này.")


def require_manager(role):
    if role not in ("admin", "owner"):
        abort(403, "Chỉ chủ sân hoặc quản trị viên được thực hiện thao tác này.")


def can_manage_venue(db, uid, role, venue_id):
    if role == "admin":
        return True
    if role != "owner":
        return False
    row = db.execute("SELECT ownerId FROM venues WHERE id=?", (venue_id,)).fetchone()
    return row is not None and row["ownerId"] == uid


def text(body, key, limit, required=True):
    value = body.get(key, "")
    if not isinstance(value, str):
        abort(400, "Dữ liệu nhập không hợp lệ.")
    value = value.strip()
    if required and not value:
        abort(400, "Vui lòng nhập đầy đủ thông tin.")
    if len(value) > limit:
        abort(400, f"Nội dung quá dài (tối đa {limit} ký tự).")
    return value


def number(body, key, low, high, message):
    value = body.get(key)
    if type(value) is not int or not low <= value <= high:
        abort(400, message)
    return value


def coord(body, key, low, high, default, message):
    value = body.get(key, default)
    if value is None or value == "":
        return default
    if not isinstance(value, (int, float)) or isinstance(value, bool):
        abort(400, message)
    value = float(value)
    if not low <= value <= high:
        abort(400, message)
    return value


def ensure_slot(db, venue_id, court, day, start, duration, except_id=""):
    venue = db.execute(
        "SELECT courtCount, active, approvalStatus FROM venues WHERE id=?",
        (venue_id,),
    ).fetchone()
    if venue is None or not venue["active"] or venue["approvalStatus"] != "approved":
        abort(404, "Sân không tồn tại hoặc chưa mở đặt.")
    if type(court) is not int or not 1 <= court <= venue["courtCount"]:
        abort(400, "Sân con không hợp lệ.")
    if not isinstance(start, str) or not re.fullmatch(r"\d{2}:00", start):
        abort(400, "Giờ bắt đầu không hợp lệ.")
    hour = int(start[:2])
    if type(duration) is not int or not 1 <= duration <= 4:
        abort(400, "Thời lượng phải từ 1 đến 4 giờ.")
    if hour not in HOURS or hour + duration > 23:
        abort(400, "Khung giờ ngoài giờ mở cửa.")
    if hour < LUNCH_HOUR < hour + duration:
        abort(400, "Không thể đặt xuyên giờ nghỉ trưa (12:00 - 13:00).")

    when = datetime.strptime(f"{day} {start}", "%Y-%m-%d %H:%M").replace(tzinfo=VN)
    now = now_vn()
    if when <= now or when.date() > now.date() + timedelta(days=90):
        abort(400, "Ngày chơi nằm ngoài thời gian cho đặt.")

    busy = db.execute("""
        SELECT 1 FROM orders
        WHERE venueId=? AND court=? AND bookingDate=? AND id<>? AND status<>?
          AND CAST(startTime AS INTEGER) < ?
          AND CAST(startTime AS INTEGER) + durationHours > ?
        LIMIT 1
    """, (venue_id, court, day, except_id, CANCELLED, hour + duration, hour)).fetchone()
    if busy:
        abort(409, "Khung giờ vừa có người đặt. Vui lòng chọn giờ khác.")


# ------------------------------------------------------------------ coupons
def money(value):
    return f"{value:,}".replace(",", ".") + "đ"


def sync_public_coupons(db, uid):
    """Mã dành cho mọi khách được cấp tự động cho người dùng này."""
    db.execute("""INSERT OR IGNORE INTO user_coupons(code, owner, maxUses)
                  SELECT code, ?, perUser FROM coupons
                  WHERE audience='all' AND active=1""", (uid,))


def coupon_discount(db, uid, code, rent):
    row = db.execute("""
        SELECT c.*, u.maxUses, u.used FROM coupons c
        JOIN user_coupons u ON u.code=c.code AND u.owner=?
        WHERE c.code=?""", (uid, code)).fetchone()
    if row is None or not row["active"]:
        abort(400, "Mã ưu đãi không khả dụng với tài khoản của bạn.")
    if now_vn().date().isoformat() > row["expires"]:
        abort(400, "Mã ưu đãi đã hết hạn.")
    if row["used"] >= row["maxUses"]:
        abort(400, "Bạn đã dùng hết số lượt của mã này.")
    if rent < row["minOrder"]:
        abort(400, f"Mã chỉ áp dụng cho đơn thuê sân từ {money(row['minOrder'])}.")
    return min(rent * row["percent"] // 100, row["maxDiscount"])


def parse_services(services):
    if not isinstance(services, list):
        abort(400, "Dịch vụ thêm không hợp lệ.")
    parsed = {}
    seen_base = set()
    for s in services:
        if not isinstance(s, str):
            abort(400, "Dịch vụ thêm không hợp lệ.")
        m = re.fullmatch(r"(.+?)(?: x(\d+))?", s.strip())
        if not m:
            abort(400, "Dịch vụ thêm không hợp lệ.")
        base = m.group(1)
        qty = int(m.group(2)) if m.group(2) else 1
        if base not in EXTRAS or not (1 <= qty <= 20) or base in seen_base:
            abort(400, "Dịch vụ thêm không hợp lệ.")
        seen_base.add(base)
        parsed[s.strip()] = EXTRAS[base] * qty
    return parsed


def quote(db, uid, body):
    venue = db.execute(
        "SELECT * FROM venues WHERE id=? AND active=1 AND approvalStatus='approved'",
        (body["venue"],),
    ).fetchone()
    if venue is None:
        abort(404, "Sân không tồn tại hoặc đã ngừng hoạt động.")
    duration, code = body["duration"], body.get("coupon") or ""
    if type(duration) is not int or not 1 <= duration <= 4:
        abort(400, "Thời lượng phải từ 1 đến 4 giờ.")
    service_map = parse_services(body["services"])
    if not isinstance(code, str):
        abort(400, "Mã ưu đãi không hợp lệ.")

    rent = venue["pricePerHour"] * duration
    discount = coupon_discount(db, uid, code, rent) if code else 0
    amount = rent - discount + sum(service_map.values())
    if type(body["expected"]) is not int or body["expected"] != amount:
        abort(409, "Giá đã thay đổi. Vui lòng quay lại và mở lại sân để cập nhật giá.")
    return amount, discount

# ------------------------------------------------------------ plain actions
GENERIC = {}


def action(name):
    def register(function):
        GENERIC[name] = function
        return function
    return register


@app.get("/uploads/<path:filename>")
def serve_upload(filename):
    return send_from_directory(UPLOAD_DIR, filename)


@action("me")
def me(db, uid, role, body):
    row = db.execute("SELECT email FROM users WHERE id=?", (uid,)).fetchone()
    return {
        "uid": uid,
        "email": row["email"] if row else "",
        "role": role,
        "isAdmin": role == "admin",
        "isOwner": role == "owner",
    }


@action("upload_image")
def upload_image(db, uid, role, body):
    require_manager(role)
    raw = text(body, "data", 4_500_000)
    ext = text(body, "ext", 10, required=False).lower().lstrip(".") or "jpg"
    if ext not in ("jpg", "jpeg", "png", "webp"):
        abort(400, "Chỉ hỗ trợ ảnh JPG, PNG hoặc WebP.")
    try:
        content = base64.b64decode(raw, validate=True)
    except Exception:
        abort(400, "Dữ liệu ảnh không hợp lệ.")
    if len(content) > 3 * 1024 * 1024:
        abort(400, "Ảnh vượt quá giới hạn 3 MB.")
    filename = f"venue_{secrets.token_hex(8)}.{ext}"
    (UPLOAD_DIR / filename).write_bytes(content)
    return {"url": f"/uploads/{filename}"}


@action("users")
def list_users(db, uid, role, body):
    require_admin(role)
    rows = db.execute("""
        SELECT u.id, u.email, u.role,
               (SELECT COUNT(*) FROM venues v WHERE v.ownerId = u.id) AS venueCount
        FROM users u
        WHERE u.email <> ''
        ORDER BY CASE u.role WHEN 'admin' THEN 0 WHEN 'owner' THEN 1 ELSE 2 END, u.email
    """).fetchall()
    return {"rows": [dict(r) for r in rows]}


@action("set_role")
def set_role(db, uid, role, body):
    require_admin(role)
    target_id = text(body, "userId", 128)
    new_role = text(body, "role", 20)
    if new_role not in ("customer", "owner"):
        abort(400, "Vai trò chỉ có thể là 'customer' hoặc 'owner'.")
    target = db.execute("SELECT id, email, role FROM users WHERE id=?", (target_id,)).fetchone()
    if target is None:
        abort(404, "Không tìm thấy người dùng.")
    if target["role"] == "admin":
        abort(400, "Không thể hạ quyền tài khoản Quản trị viên.")
    db.execute("UPDATE users SET role=? WHERE id=?", (new_role, target_id))
    if new_role == "owner":
        notify(db, target_id, "Bạn đã được cấp quyền Chủ sân",
               "Tài khoản của bạn giờ có thể đăng ký cụm sân mới và duyệt đơn đặt sân của khách.")
    else:
        notify(db, target_id, "Thay đổi quyền tài khoản",
               "Tài khoản của bạn đã chuyển về quyền Khách hàng.")
    return {"ok": True}


@action("venues")
def venues(db, uid, role, body):
    scope = body.get("scope") or "public"
    if scope == "admin":
        require_admin(role)
        rows = db.execute("""
            SELECT v.*, COALESCE(u.email, '') AS ownerEmail
            FROM venues v
            LEFT JOIN users u ON u.id = v.ownerId
            ORDER BY CASE v.approvalStatus WHEN 'pending' THEN 0 WHEN 'approved' THEN 1 ELSE 2 END, v.rowid
        """).fetchall()
    elif scope == "owner":
        require_manager(role)
        if role == "admin":
            rows = db.execute("""
                SELECT v.*, COALESCE(u.email, '') AS ownerEmail
                FROM venues v LEFT JOIN users u ON u.id = v.ownerId
                ORDER BY v.rowid
            """).fetchall()
        else:
            rows = db.execute("""
                SELECT v.*, COALESCE(u.email, '') AS ownerEmail
                FROM venues v LEFT JOIN users u ON u.id = v.ownerId
                WHERE v.ownerId = ?
                ORDER BY v.rowid
            """, (uid,)).fetchall()
    else:
        rows = db.execute("""
            SELECT v.*, COALESCE(u.email, '') AS ownerEmail
            FROM venues v LEFT JOIN users u ON u.id = v.ownerId
            WHERE v.approvalStatus = 'approved'
            ORDER BY v.rowid
        """).fetchall()
    return {"rows": [venue_json(r) for r in rows]}
@action("venue_save")
def venue_save(db, uid, role, body):
    require_manager(role)
    vid = body.get("id") or ""
    if vid and not re.fullmatch(r"venue_[0-9a-z_]{3,32}", str(vid)):
        abort(400, "Mã sân không hợp lệ.")
    name, address = text(body, "name", 120), text(body, "address", 200)
    sport, court_type = text(body, "sport", 40), text(body, "courtType", 80)
    description = text(body, "description", 600, required=False)
    count = number(body, "courtCount", 1, 20, "Số sân con phải từ 1 đến 20.")
    price = number(body, "pricePerHour", 1000, 50_000_000, "Giá thuê không hợp lệ.")
    lat = coord(body, "latitude", -90.0, 90.0, 10.7769, "Vĩ độ (latitude) không hợp lệ.")
    lng = coord(body, "longitude", -180.0, 180.0, 106.7009, "Kinh độ (longitude) không hợp lệ.")
    image_url = text(body, "imageUrl", 500, required=False)
    if image_url and not (image_url.startswith("https://") or image_url.startswith("http://") or image_url.startswith("/uploads/")):
        abort(400, "Đường dẫn ảnh không hợp lệ.")
    amenities = body.get("amenities", [])
    if (not isinstance(amenities, list) or len(amenities) > 30
            or not all(isinstance(a, str) and len(a) <= 60 for a in amenities)):
        abort(400, "Danh sách tiện ích không hợp lệ.")
    amenities = json.dumps([a.strip() for a in amenities if a.strip()], ensure_ascii=False)

    existing = db.execute("SELECT * FROM venues WHERE id=?", (vid,)).fetchone() if vid else None
    if existing and role == "owner" and existing["ownerId"] != uid:
        abort(403, "Bạn chỉ được chỉnh sửa cụm sân do mình quản lý.")

    owner_id = existing["ownerId"] if existing else (uid if role == "owner" else "")
    if role == "admin" and "ownerEmail" in body:
        owner_email = text(body, "ownerEmail", 200, required=False).lower()
        if owner_email:
            owner_row = db.execute("SELECT id, role FROM users WHERE lower(email)=?", (owner_email,)).fetchone()
            if owner_row is None:
                abort(404, "Không tìm thấy tài khoản chủ sân với email này.")
            if owner_row["role"] == "customer":
                db.execute("UPDATE users SET role='owner' WHERE id=?", (owner_row["id"],))
            owner_id = owner_row["id"]
        else:
            owner_id = ""

    if existing and count < existing["courtCount"]:
        busy = db.execute("""SELECT 1 FROM orders WHERE venueId=? AND court>? AND status<>?
                             AND bookingDate>=? LIMIT 1""",
                          (vid, count, CANCELLED, now_vn().date().isoformat())).fetchone()
        if busy:
            abort(409, "Không thể giảm số sân con vì còn đơn đặt sắp tới ở các sân bị bỏ.")

    if existing:
        approval = existing["approvalStatus"]
        if role == "owner" and approval == "rejected":
            approval = "pending"
        elif role == "admin":
            approval = "approved"
        db.execute("""UPDATE venues SET name=?,address=?,sport=?,courtType=?,courtCount=?,
                      pricePerHour=?,description=?,amenities=?,latitude=?,longitude=?,
                      imageUrl=?,ownerId=?,approvalStatus=? WHERE id=?""",
                   (name, address, sport, court_type, count, price, description,
                    amenities, lat, lng, image_url, owner_id, approval, vid))
    else:
        vid = vid or "venue_" + secrets.token_hex(6)
        approval = "approved" if role == "admin" else "pending"
        db.execute("""INSERT INTO venues(id,name,address,sport,courtType,courtCount,
                      pricePerHour,description,amenities,latitude,longitude,imageUrl,
                      ownerId,approvalStatus)
                      VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
                   (vid, name, address, sport, court_type, count, price, description,
                    amenities, lat, lng, image_url, owner_id, approval))
        if role == "owner":
            admins = db.execute("SELECT id FROM users WHERE role='admin'").fetchall()
            for a in admins:
                notify(db, a["id"], "Có cụm sân mới chờ duyệt",
                       f"Chủ sân vừa đăng ký \"{name}\" ({address}). Hãy vào tab Quản lý sân để phê duyệt.")
    return {"ok": True, "id": vid}


@action("venue_approve")
def venue_approve(db, uid, role, body):
    require_admin(role)
    vid = text(body, "id", 40)
    decision = text(body, "status", 20)
    if decision not in ("approved", "rejected"):
        abort(400, "Trạng thái duyệt sân không hợp lệ.")
    venue = db.execute("SELECT name, ownerId FROM venues WHERE id=?", (vid,)).fetchone()
    if venue is None:
        abort(404, "Không tìm thấy cụm sân.")
    db.execute("UPDATE venues SET approvalStatus=?, active=? WHERE id=?",
               (decision, 1 if decision == "approved" else 0, vid))
    if venue["ownerId"]:
        if decision == "approved":
            notify(db, venue["ownerId"], "Cụm sân đã được phê duyệt",
                   f"\"{venue['name']}\" đã được quản trị viên duyệt và hiển thị cho khách đặt sân.")
        else:
            notify(db, venue["ownerId"], "Cụm sân chưa được duyệt",
                   f"\"{venue['name']}\" bị từ chối. Vui lòng cập nhật lại thông tin để gửi duyệt lại.")
    return {"ok": True}


@action("venue_toggle")
def venue_toggle(db, uid, role, body):
    require_manager(role)
    vid = text(body, "id", 40)
    if not can_manage_venue(db, uid, role, vid):
        abort(403, "Bạn không có quyền thao tác trên cụm sân này.")
    active = body.get("active") is True
    if not active:
        busy = db.execute("""SELECT 1 FROM orders WHERE venueId=? AND status<>?
                             AND bookingDate>=? LIMIT 1""",
                          (vid, CANCELLED, now_vn().date().isoformat())).fetchone()
        if busy:
            abort(409, "Sân còn đơn đặt sắp tới nên chưa thể tạm ngưng.")
    db.execute("UPDATE venues SET active=? WHERE id=?", (1 if active else 0, vid))
    return {"ok": True}


@action("venue_delete")
def venue_delete(db, uid, role, body):
    require_manager(role)
    vid = text(body, "id", 40)
    if not can_manage_venue(db, uid, role, vid):
        abort(403, "Bạn không có quyền xóa cụm sân này.")
    busy = db.execute("""SELECT 1 FROM orders WHERE venueId=? AND status<>?
                         AND bookingDate>=? LIMIT 1""",
                      (vid, CANCELLED, now_vn().date().isoformat())).fetchone()
    if busy:
        abort(409, "Sân còn đơn đặt sắp tới nên chưa thể xóa.")
    db.execute("UPDATE venues SET active=0 WHERE id=?", (vid,))
    return {"ok": True}


@action("my_coupons")
def my_coupons(db, uid, role, body):
    sync_public_coupons(db, uid)
    rows = db.execute("""
        SELECT c.code,c.title,c.description,c.percent,c.maxDiscount,c.minOrder,
               c.expires,c.active,u.maxUses,u.used
        FROM coupons c JOIN user_coupons u ON u.code=c.code AND u.owner=?
        WHERE c.active=1 ORDER BY c.expires""", (uid,)).fetchall()
    return {"rows": [{**dict(r), "active": bool(r["active"])} for r in rows]}


@action("coupon_list")
def coupon_list(db, uid, role, body):
    require_admin(role)
    rows = db.execute("""
        SELECT c.*,
          (SELECT COUNT(*) FROM user_coupons u WHERE u.code=c.code) AS granted,
          (SELECT COALESCE(SUM(used),0) FROM user_coupons u WHERE u.code=c.code) AS usedTotal
        FROM coupons c ORDER BY c.expires DESC""").fetchall()
    return {"rows": [{**dict(r), "active": bool(r["active"])} for r in rows]}


@action("coupon_save")
def coupon_save(db, uid, role, body):
    require_admin(role)
    code = text(body, "code", 20).upper()
    if not re.fullmatch(r"[A-Z0-9]{3,20}", code):
        abort(400, "Mã chỉ gồm chữ không dấu và số, dài 3 đến 20 ký tự.")
    title = text(body, "title", 80)
    description = text(body, "description", 200, required=False)
    percent = number(body, "percent", 1, 100, "Phần trăm giảm phải từ 1 đến 100.")
    cap = number(body, "maxDiscount", 1000, 50_000_000, "Mức giảm tối đa không hợp lệ.")
    minimum = number(body, "minOrder", 0, 50_000_000, "Đơn tối thiểu không hợp lệ.")
    per_user = number(body, "perUser", 1, 100, "Số lượt mỗi khách phải từ 1 đến 100.")
    audience = body.get("audience")
    if audience not in ("all", "selected"):
        abort(400, "Đối tượng áp dụng không hợp lệ.")
    expires = text(body, "expires", 10)
    try:
        datetime.strptime(expires, "%Y-%m-%d")
    except ValueError:
        abort(400, "Ngày hết hạn phải có dạng YYYY-MM-DD.")
    db.execute("""INSERT INTO coupons(code,title,description,percent,maxDiscount,minOrder,
                  expires,active,audience,perUser) VALUES(?,?,?,?,?,?,?,1,?,?)
                  ON CONFLICT(code) DO UPDATE SET title=excluded.title,
                  description=excluded.description, percent=excluded.percent,
                  maxDiscount=excluded.maxDiscount, minOrder=excluded.minOrder,
                  expires=excluded.expires, audience=excluded.audience,
                  perUser=excluded.perUser""",
               (code, title, description, percent, cap, minimum, expires, audience, per_user))
    return {"ok": True}


@action("coupon_toggle")
def coupon_toggle(db, uid, role, body):
    require_admin(role)
    db.execute("UPDATE coupons SET active=? WHERE code=?",
               (1 if body.get("active") is True else 0, text(body, "code", 20)))
    return {"ok": True}


@action("coupon_delete")
def coupon_delete(db, uid, role, body):
    require_admin(role)
    code = text(body, "code", 20)
    db.execute("DELETE FROM coupons WHERE code=?", (code,))
    db.execute("DELETE FROM user_coupons WHERE code=?", (code,))
    return {"ok": True}


@action("coupon_grant")
def coupon_grant(db, uid, role, body):
    require_admin(role)
    code = text(body, "code", 20)
    email = text(body, "email", 200).lower()
    uses = number(body, "uses", 1, 100, "Số lượt phải từ 1 đến 100.")
    coupon = db.execute("SELECT title FROM coupons WHERE code=?", (code,)).fetchone()
    if coupon is None:
        abort(404, "Không tìm thấy mã ưu đãi.")
    user = db.execute("SELECT id FROM users WHERE lower(email)=?", (email,)).fetchone()
    if user is None:
        abort(404, "Chưa có khách nào đăng nhập app bằng email này.")
    db.execute("""INSERT INTO user_coupons(code,owner,maxUses) VALUES(?,?,?)
                  ON CONFLICT(code,owner) DO UPDATE SET maxUses=excluded.maxUses""",
               (code, user["id"], uses))
    notify(db, user["id"], "Bạn nhận được mã ưu đãi",
           f"Mã {code} ({coupon['title']}) dùng được {uses} lần. "
           "Chọn mã ngay ở bước thanh toán khi đặt sân.")
    return {"ok": True}


@action("notifications")
def notifications(db, uid, role, body):
    rows = db.execute("""SELECT id,title,body,createdAt,isRead,orderId FROM notifications
                         WHERE owner=? ORDER BY id DESC LIMIT 100""", (uid,)).fetchall()
    return {"rows": [dict(r) for r in rows]}


@action("unread")
def unread(db, uid, role, body):
    count = db.execute("SELECT COUNT(*) FROM notifications WHERE owner=? AND isRead=0",
                       (uid,)).fetchone()[0]
    return {"count": count}


@action("notifications_read")
def notifications_read(db, uid, role, body):
    db.execute("UPDATE notifications SET isRead=1 WHERE owner=?", (uid,))
    return {"ok": True}


@action("list")
def list_orders(db, uid, role, body):
    scope = body.get("scope") or ("admin" if body.get("admin") is True else "customer")
    if scope == "admin":
        require_admin(role)
        rows = db.execute("""
            SELECT o.*, COALESCE(u.email, '') AS customerEmail
            FROM orders o
            LEFT JOIN users u ON u.id = o.owner
            ORDER BY o.createdAt DESC
        """)
    elif scope == "owner":
        require_manager(role)
        if role == "admin":
            rows = db.execute("""
                SELECT o.*, COALESCE(u.email, '') AS customerEmail
                FROM orders o
                LEFT JOIN users u ON u.id = o.owner
                ORDER BY o.createdAt DESC
            """)
        else:
            rows = db.execute("""
                SELECT o.*, COALESCE(u.email, '') AS customerEmail
                FROM orders o
                JOIN venues v ON v.id = o.venueId
                LEFT JOIN users u ON u.id = o.owner
                WHERE v.ownerId = ?
                ORDER BY o.createdAt DESC
            """, (uid,))
    else:
        rows = db.execute(
            "SELECT * FROM orders WHERE owner=? ORDER BY createdAt DESC",
            (uid,),
        )
    return {"rows": [public_row(row) for row in rows]}


@action("slots")
def slots(db, uid, role, body):
    rows = db.execute("""
        SELECT startTime,durationHours FROM orders
        WHERE venueId=? AND court=? AND bookingDate=? AND status<>?
          AND NOT (id=? AND owner=?)
    """, (body["venue"], body["court"], body["day"], CANCELLED,
          body.get("except", ""), uid))
    hours = set()
    for row in rows:
        start = int(row["startTime"][:2])
        hours.update(range(start, start + row["durationHours"]))
    return {"hours": [f"{h:02}:00" for h in sorted(hours)]}


# ------------------------------------------------------------- order actions
@app.post("/api/<name>")
def api(name):
    print(f"[API Firebase] {request.path} | file={__file__}", flush=True)
    uid, claim_role, email = identity()
    body = request.get_json()
    if not isinstance(body, dict):
        abort(400, "Nội dung phải là JSON.")

    pending_checkout = None
    with database() as db:
        role = resolve_role(db, uid, claim_role, email)
        expire(db)

        if name in GENERIC:
            return jsonify(GENERIC[name](db, uid, role, body))

        ref = body["id"]
        if not isinstance(ref, str) or not re.fullmatch(r"SB[0-9a-f]{24}", ref):
            abort(400, "Mã đơn không hợp lệ.")

        if name == "reserve":
            old = db.execute("SELECT owner FROM orders WHERE id=?", (ref,)).fetchone()
            if old:
                if old["owner"] != uid:
                    abort(409, "Mã đơn không khả dụng.")
                return jsonify(ok=True)

            method = body["method"]
            if method not in ("momo", "bank", "zalopay"):
                abort(400, "Hãy chọn phương thức thanh toán.")
            day = body["day"]
            ensure_slot(db, body["venue"], body["court"], day, body["start"],
                        body["duration"])
            sync_public_coupons(db, uid)
            amount, discount = quote(db, uid, body)
            code = body.get("coupon") or ""
            if code:
                db.execute("""UPDATE user_coupons SET used=used+1
                              WHERE code=? AND owner=?""", (code, uid))
            services = parse_services(body["services"])
            now = now_vn()
            db.execute("""
                INSERT INTO orders
                    (id,owner,venueId,court,bookingDate,startTime,durationHours,
                     totalPrice,discount,createdAt,services,coupon,method,gatewayRef,
                     payment,status,expiry)
                VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
            """, (
                ref, uid, body["venue"], body["court"], day, body["start"],
                body["duration"], amount, discount, now.replace(tzinfo=None).isoformat(),
                json.dumps(services, ensure_ascii=False), code, method,
                now.strftime("%y%m%d") + "_" + ref, "pending", WAIT,
                int(time.time()) + 900,
            ))
            return jsonify(ok=True)

        row = get_order(db, ref)
        is_venue_manager = can_manage_venue(db, uid, role, row["venueId"])
        if row["owner"] != uid and not is_venue_manager:
            abort(403, "Bạn không có quyền trên đơn này.")

        if name == "checkout":
            if row["owner"] != uid:
                abort(403, "Chỉ chủ đơn được mở thanh toán.")
            if row["payment"] == "pending" and body.get("open") and not row["url"]:
                pending_checkout = row  # gọi cổng ngoài giao dịch DB
            else:
                return jsonify(state=row["payment"], url=row["url"])

        elif name == "approve":
            if not is_venue_manager:
                abort(403, "Chỉ chủ sân hoặc quản trị viên được duyệt đơn này.")
            if row["payment"] != "paid" or row["status"] != REVIEW:
                return jsonify(ok=False)
            db.execute("UPDATE orders SET status=? WHERE id=?", (APPROVED, ref))
            actor = "Chủ sân" if role == "owner" else "Quản trị viên"
            notify(db, row["owner"], "Đơn đặt sân đã được duyệt",
                   f"{actor} đã xác nhận: {order_label(db, row)}. Hẹn gặp bạn tại sân!",
                   ref)
            return jsonify(ok=True)

        elif name in ("cancel", "move"):
            if row["status"] not in (REVIEW, APPROVED):
                abort(409, "Trạng thái hiện tại không cho đổi hoặc hủy.")
            old_start = datetime.fromisoformat(
                row["bookingDate"] + "T" + row["startTime"]).replace(tzinfo=VN)
            by_manager = is_venue_manager and name == "cancel" and body.get("admin") is True
            if not by_manager and old_start < now_vn() + timedelta(hours=1):
                abort(409, "Chỉ được đổi hoặc hủy trước ít nhất 60 phút.")
            label = order_label(db, row)
            if name == "cancel":
                db.execute("UPDATE orders SET status=? WHERE id=?", (CANCELLED, ref))
                if by_manager and row["owner"] != uid:
                    release_coupon(db, row)
                    actor = "Chủ sân" if role == "owner" else "Quản trị viên"
                    refund = (" Khoản đã thanh toán sẽ được liên hệ hoàn lại."
                              if row["payment"] == "paid" else "")
                    notify(db, row["owner"], "Đơn đặt sân bị từ chối",
                           f"{actor} đã từ chối hoặc hủy: {label}.{refund}", ref)
                else:
                    refund = (" Khoản đã thanh toán sẽ được xử lý hoàn lại trong 1–3 ngày làm việc."
                              if row["payment"] == "paid" else "")
                    notify(db, row["owner"], "Đã hủy đặt sân",
                           f"Bạn đã hủy: {label}.", ref)
            else:
                if [row["bookingDate"], row["startTime"], row["court"]] != body["original"]:
                    abort(409, "Đơn đã thay đổi. Hãy mở lại lịch.")
                ensure_slot(db, row["venueId"], body["court"], body["day"],
                            body["start"], row["durationHours"], ref)
                db.execute("""UPDATE orders SET court=?,bookingDate=?,startTime=?
                              WHERE id=?""", (body["court"], body["day"], body["start"], ref))
                moved = dict(row, court=body["court"], bookingDate=body["day"],
                             startTime=body["start"])
                notify(db, row["owner"], "Đã đổi lịch đặt sân",
                       f"Lịch mới: {order_label(db, moved)}.", ref)
            return jsonify(ok=True)

        else:
            abort(404, "Thao tác không tồn tại.")

    # Chỉ tới đây khi checkout cần mở cổng thanh toán.
    url = start_checkout(pending_checkout)
    with database() as db:
        saved = db.execute("SELECT url FROM orders WHERE id=?", (ref,)).fetchone()
        if saved and saved["url"]:
            url = saved["url"]
        else:
            db.execute("UPDATE orders SET url=? WHERE id=?", (url, ref))
    return jsonify(state=pending_checkout["payment"], url=url)


# ----------------------------------------------------------------- payments
def settle_order(db, row, success):
    if row["payment"] == "paid":
        return
    label = order_label(db, row)
    if success:
        status = REVIEW if row["status"] == WAIT else CANCELLED
        db.execute("UPDATE orders SET payment='paid',status=? WHERE id=?",
                   (status, row["id"]))
        if status == REVIEW:
            notify(db, row["owner"], "Thanh toán thành công",
                   f"Đã nhận {money(row['totalPrice'])} cho {label}. "
                   "Đơn đang chờ chủ sân xác nhận.", row["id"])
            venue = db.execute("SELECT ownerId FROM venues WHERE id=?", (row["venueId"],)).fetchone()
            if venue and venue["ownerId"]:
                notify(db, venue["ownerId"], "Có đơn đặt sân mới cần duyệt",
                       f"Khách đã thanh toán cho {label}. Vui lòng kiểm tra và duyệt đơn.",
                       row["id"])
        else:
            notify(db, row["owner"], "Đã nhận tiền nhưng đơn hết hạn giữ chỗ",
                   f"{label} đã quá 15 phút giữ chỗ. Vui lòng liên hệ hỗ trợ để hoàn tiền.",
                   row["id"])
    elif row["payment"] == "pending":
        db.execute("UPDATE orders SET payment='failed',status=? WHERE id=?",
                   (CANCELLED, row["id"]))
        release_coupon(db, row)
        notify(db, row["owner"], "Thanh toán không thành công",
               f"{label} chưa được thanh toán nên đã bị hủy. Bạn có thể đặt lại.",
               row["id"])


def settle(provider, ref, amount, success):
    with database() as db:
        expire(db)
        column = "id" if provider == "momo" else "gatewayRef"
        row = db.execute(f"SELECT * FROM orders WHERE {column}=?", (ref,)).fetchone()
        if row is None or row["totalPrice"] != amount:
            raise ValueError("Không khớp mã đơn hoặc số tiền.")
        if (row["method"] == "momo") != (provider == "momo"):
            raise ValueError("Không khớp phương thức thanh toán.")
        settle_order(db, row, success)


@app.post("/callback/momo")
def momo_callback():
    ref, amount, code = read_momo_callback(request.get_json())
    if code == 0:
        settle("momo", ref, amount, True)
    elif code in (1003, 1005, 1006):
        settle("momo", ref, amount, False)
    return "", 204


@app.post("/callback/zalo")
def zalo_callback():
    try:
        ref, amount = read_zalo_callback(request.get_json())
        settle("zalo", ref, amount, True)
        return jsonify(return_code=1, return_message="success")
    except (KeyError, ValueError, TypeError):
        return jsonify(return_code=-1, return_message="invalid callback")


@app.get("/return")
def payment_return():
    return "Bạn có thể quay lại SportBooking và mở Lịch đặt để xem kết quả."


# ---------------------------------------------- trang thanh toán giả (mock)
PAGE = """<!doctype html><html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Thanh toán thử nghiệm</title><style>
body{{font-family:sans-serif;background:#f4f7f3;margin:0;padding:24px;color:#14213d}}
.card{{background:#fff;border-radius:18px;padding:22px;max-width:420px;margin:auto;
box-shadow:0 2px 12px #0001}}h2{{margin:0 0 6px}}.muted{{color:#6b7280;font-size:13px}}
.amount{{font-size:30px;font-weight:800;color:#2e7d4f;margin:14px 0}}
button{{width:100%;padding:14px;border:0;border-radius:12px;font-size:16px;
font-weight:700;margin-top:10px}}.ok{{background:#2e7d4f;color:#fff}}
.fail{{background:#fde8e6;color:#b42318}}</style></head><body><div class="card">{content}
</div></body></html>"""


def mock_order(ref):
    if not mock_mode():
        abort(404, "Không tồn tại.")
    if not re.fullmatch(r"SB[0-9a-f]{24}", ref):
        abort(400, "Mã đơn không hợp lệ.")
    with database() as db:
        expire(db)
        row = db.execute("SELECT * FROM orders WHERE id=?", (ref,)).fetchone()
        if row is None:
            abort(404, "Không tìm thấy đơn.")
        return dict(row), order_label(db, row)


@app.get("/mock/pay/<ref>")
def mock_pay_page(ref):
    row, label = mock_order(ref)
    if row["payment"] != "pending":
        content = ("<h2>Giao dịch đã kết thúc</h2><p class='muted'>Trạng thái: "
                   f"{html.escape(row['payment'])}. Hãy quay lại SportBooking.</p>")
    else:
        content = (
            "<h2>Cổng thanh toán thử nghiệm</h2>"
            f"<p class='muted'>{html.escape(label)}</p>"
            f"<div class='amount'>{money(row['totalPrice'])}</div>"
            "<form method='post'>"
            "<button class='ok' name='result' value='ok'>Thanh toán thành công</button>"
            "<button class='fail' name='result' value='fail'>Giả lập thất bại</button>"
            "</form>"
        )
    return PAGE.format(content=content)


@app.post("/mock/pay/<ref>")
def mock_pay_submit(ref):
    row, _ = mock_order(ref)
    ok = request.form.get("result") == "ok"
    with database() as db:
        expire(db)
        fresh = db.execute("SELECT * FROM orders WHERE id=?", (ref,)).fetchone()
        if fresh and fresh["payment"] == "pending":
            settle_order(db, dict(fresh), ok)
    msg = "Thanh toán thành công." if ok else "Đã ghi nhận thanh toán thất bại."
    return PAGE.format(
        content=f"<h2>{msg}</h2><p class='muted'>Hãy quay lại ứng dụng SportBooking.</p>"
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.getenv("PORT", "8080")), debug=True)