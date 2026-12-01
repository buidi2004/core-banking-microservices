#!/usr/bin/env python3
"""Phase 3 Data Migration: Chuyển dữ liệu eKYC từ ewallet_identity_db sang ewallet_ekyc_db + MinIO.

Mặc định chạy ở chế độ --dry-run (không ghi vào DB/MinIO đích). Truyền --execute để thực thi idempotent.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import os
import sys


def main() -> int:
    parser = argparse.ArgumentParser(description="Migrate KYC rows & base64 images to ekyc-service + MinIO")
    parser.add_argument("--identity-dsn", default=os.getenv("IDENTITY_DB_DSN", "postgresql://identity_db_user:IdentityDb#Secure2025!@localhost:5433/ewallet_identity_db"))
    parser.add_argument("--ekyc-dsn", default=os.getenv("EKYC_DB_DSN", "postgresql://ekyc_db_user:EkycDb#Secure2026!@localhost:5440/ewallet_ekyc_db"))
    parser.add_argument("--minio-endpoint", default=os.getenv("MINIO_ENDPOINT", "http://localhost:9000"))
    parser.add_argument("--minio-bucket", default=os.getenv("MINIO_BUCKET", "ekyc-documents"))
    parser.add_argument("--minio-access-key", default=os.getenv("MINIO_ACCESS_KEY", "minioadmin"))
    parser.add_argument("--minio-secret-key", default=os.getenv("MINIO_SECRET_KEY", "MinioSecure#2026!"))
    parser.add_argument("--execute", action="store_true", help="Thực sự ghi dữ liệu (mặc định chỉ dry-run)")
    args = parser.parse_args()

    try:
        import psycopg2  # type: ignore
    except ImportError:
        print("Cần cài psycopg2-binary (hoặc psycopg) để chạy migration script.", file=sys.stderr)
        return 1

    src = psycopg2.connect(args.identity_dsn)
    dst = psycopg2.connect(args.ekyc_dsn)

    s3_client = None
    sse_supported = True
    if args.execute:
        try:
            import boto3  # type: ignore
            from botocore.exceptions import ClientError  # type: ignore

            s3_client = boto3.client(
                "s3",
                endpoint_url=args.minio_endpoint,
                aws_access_key_id=args.minio_access_key,
                aws_secret_access_key=args.minio_secret_key,
            )
            existing = {b["Name"] for b in s3_client.list_buckets().get("Buckets", [])}
            if args.minio_bucket not in existing:
                s3_client.create_bucket(Bucket=args.minio_bucket)
        except ImportError:
            print("Cần boto3 để upload ảnh lên MinIO khi chạy --execute.", file=sys.stderr)
            return 1

    with src.cursor() as sc, dst.cursor() as dc:
        sc.execute(
            """
            SELECT id, user_id, document_type, document_number, front_image_url, back_image_url, face_image_url,
                   ocr_extracted_data::text, verification_status, reject_reason, verified_by, verified_at,
                   liveness_score, face_similarity, ekyc_session_id, decision, created_at
            FROM user_kycs
            """
        )
        kyc_rows = sc.fetchall()

        sc.execute(
            "SELECT user_id, chip_photo_b64, front_image_b64, back_image_b64, selfie_image_b64 FROM user_kyc_images"
        )
        img_by_user = {r[0]: r[1:] for r in sc.fetchall()}

        sc.execute("SELECT user_id, embedding_json, model_version, source_session_id, created_at, updated_at FROM user_biometric_templates")
        tpl_rows = sc.fetchall()

        print(f"Found {len(kyc_rows)} user_kycs, {len(img_by_user)} user_kyc_images, {len(tpl_rows)} biometric_templates")
        if not args.execute:
            print("Dry-run mode complete. Re-run with --execute to apply migration.")
            return 0

        for row in kyc_rows:
            (
                kyc_id, user_id, doc_type, doc_num, front_url, back_url, face_url,
                ocr_json, ver_status, reject_reason, verified_by, verified_at,
                liveness, sim, sess_id, decision, created_at
            ) = row
            doc_hash = hashlib.sha256(doc_num.encode("utf-8")).hexdigest() if doc_num else None
            masked = ("*" * max(0, len(doc_num) - 4) + doc_num[-4:]) if doc_num else "****"

            chip_key = front_key = back_key = selfie_key = None
            imgs = img_by_user.get(user_id)
            if imgs:
                for kind, b64_val in zip(("chip", "front", "back", "selfie"), imgs):
                    if not b64_val:
                        continue
                    raw = base64.b64decode("".join(b64_val.split()))
                    obj_key = f"{user_id}/migrated/{kind}.jpg"
                    put_kwargs = {
                        "Bucket": args.minio_bucket,
                        "Key": obj_key,
                        "Body": raw,
                        "ContentType": "image/jpeg",
                    }
                    if sse_supported:
                        try:
                            s3_client.put_object(**put_kwargs, ServerSideEncryption="AES256")
                        except ClientError as exc:
                            err_code = exc.response.get("Error", {}).get("Code", "")
                            status_code = exc.response.get("ResponseMetadata", {}).get("HTTPStatusCode")
                            if err_code == "NotImplemented" or status_code == 501:
                                sse_supported = False
                                s3_client.put_object(**put_kwargs)
                            else:
                                raise
                    else:
                        s3_client.put_object(**put_kwargs)
                    if kind == "chip":
                        chip_key = obj_key
                    elif kind == "front":
                        front_key = obj_key
                    elif kind == "back":
                        back_key = obj_key
                    elif kind == "selfie":
                        selfie_key = obj_key

            dc.execute(
                """
                INSERT INTO ekyc_applications (
                    id, user_id, session_id, document_type, document_number, document_number_hash,
                    document_number_masked, front_image_url, back_image_url, face_image_url,
                    front_object_key, back_object_key, chip_object_key, selfie_object_key,
                    ocr_extracted_data, verification_status, decision, liveness_score, face_similarity,
                    reject_reason, verified_by, verified_at, created_at
                ) VALUES (
                    %s, %s, %s, %s, %s, %s, %s, %s, %s, %s,
                    %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s
                )
                ON CONFLICT (id) DO NOTHING
                """,
                (
                    kyc_id, user_id, sess_id, doc_type, doc_num, doc_hash, masked,
                    front_url, back_url, face_url,
                    front_key, back_key, chip_key, selfie_key,
                    ocr_json, ver_status, decision, liveness, sim,
                    reject_reason, verified_by, verified_at, created_at,
                ),
            )

        for user_id, emb_json, model_ver, sess_id, created_at, updated_at in tpl_rows:
            dc.execute(
                """
                INSERT INTO biometric_templates (
                    user_id, embedding_json, model_name, model_version, source_session_id, created_at, updated_at
                ) VALUES (%s, %s, %s, %s, %s, %s, %s)
                ON CONFLICT (user_id) DO NOTHING
                """,
                (user_id, emb_json, "w600k_r50.onnx", model_ver or "arcface-w600k-r50@1.0.0", sess_id, created_at, updated_at),
            )

        dst.commit()
        print("Migration committed successfully.")

    src.close()
    dst.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
