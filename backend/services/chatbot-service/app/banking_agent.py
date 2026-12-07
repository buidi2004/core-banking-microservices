"""
Financial ReAct Agent with Tool Use / Function Calling
Kiến trúc Agent Ngân Hàng Tự Quyết (Autonomous Tool-Using Financial Agent):
1. Nhận thức người dùng (Pre-loaded User Context: số dư, KYC, sản phẩm)
2. Viết lại câu truy vấn (Query Rewriter & Ambiguity Resolver)
3. Vòng lặp ReAct Loop (Suy nghĩ -> Gọi công cụ -> Đọc kết quả -> Trả lời)
4. Bảo mật cấp ngân hàng: user_id do backend quản lý, tool chỉ đọc, deterministic math
"""

import asyncio
import concurrent.futures
import json
import logging
import re
import time
import unicodedata
import uuid
from datetime import datetime, timezone
from typing import List, Dict, Any, Optional, Tuple

from app.schemas import MessageItem, ChatResponse, ActionItem, VALID_APP_ROUTES
from app import rate_config
from app.financial_calculator import (
    calculate_savings_compound,
    calculate_loan_amortization,
    calculate_target_goal_savings,
    format_vnd,
    extract_amount_from_text,
    extract_term_years_from_text,
    generate_comprehensive_financial_analysis
)
from app.vietnamese_nlp import normalize_vietnamese_query, enrich_smart_quick_replies, detect_query_topic, generate_query_variants
from app.config import settings
from app.output_validator import sanitize_and_validate_output

logger = logging.getLogger("banking_agent")

# ==============================================================================
# 1. KHAI BÁO CÔNG CỤ (BANKING TOOLS SPECIFICATION - OPENAI / GEMINI SCHEMA)
# ==============================================================================

BANKING_TOOLS = [
    {
        "type": "function",
        "function": {
            "name": "get_account_summary",
            "description": "Lấy thông tin tài chính người dùng hiện tại gồm số dư ví khả dụng, trạng thái định danh eKYC, hạn mức giao dịch trong ngày và danh sách các sản phẩm đang sở hữu. Công cụ này chỉ đọc dữ liệu của khách hàng đang đăng nhập.",
            "parameters": {
                "type": "object",
                "properties": {},
                "required": []
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_recent_transactions",
            "description": "Lấy lịch sử các giao dịch gần đây của người dùng hiện tại (chuyển tiền, nhận tiền, thanh toán, nạp rút).",
            "parameters": {
                "type": "object",
                "properties": {
                    "limit": {
                        "type": "integer",
                        "description": "Số lượng giao dịch cần tra cứu (mặc định 5, tối đa 10)",
                        "default": 5
                    }
                },
                "required": []
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_financial_reminders",
            "description": "Lấy danh sách các lời nhắc tài chính thông minh (hóa đơn điện nước, hạn thẻ tín dụng, lịch trả nợ vay, ngày đáo hạn sổ tiết kiệm, cảnh báo hạn mức chi tiêu 80%) của người dùng hiện tại.",
            "parameters": {
                "type": "object",
                "properties": {},
                "required": []
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_interest_rates",
            "description": "Tra cứu bảng lãi suất niêm yết chính thức hiện hành của Ngân hàng Số Sen Hồng cho sản phẩm Tiết kiệm có kỳ hạn (1, 3, 6, 12, 24, 36 tháng) hoặc gói Vay tiêu dùng tín chấp Quick Loan.",
            "parameters": {
                "type": "object",
                "properties": {
                    "product_type": {
                        "type": "string",
                        "enum": ["SAVINGS", "LOAN"],
                        "description": "Loại sản phẩm cần tra cứu: 'SAVINGS' (tiết kiệm) hoặc 'LOAN' (vay tiêu dùng)"
                    },
                    "term_months": {
                        "type": "integer",
                        "description": "Kỳ hạn tính theo tháng (ví dụ: 1, 3, 6, 12, 24, 36). Nếu để trống sẽ trả về bảng lãi suất của toàn bộ các kỳ hạn."
                    }
                },
                "required": ["product_type"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "calculate_interest",
            "description": "Động cơ tính toán tài chính chuẩn xác 100% bằng code số học thuần túy (Deterministic Math Calculator): tính lãi kép tiết kiệm tái tục cả gốc và lãi, tính lịch trả nợ vay theo dư nợ giảm dần, hoặc tính kế hoạch gửi góp mục tiêu hàng tháng.",
            "parameters": {
                "type": "object",
                "properties": {
                    "calculation_type": {
                        "type": "string",
                        "enum": ["SAVINGS_COMPOUND", "LOAN_DECLINING", "SAVINGS_GOAL"],
                        "description": "Loại nghiệp vụ tính toán: 'SAVINGS_COMPOUND' (tiết kiệm sinh lời lãi kép 1-10 năm), 'LOAN_DECLINING' (vay Quick Loan dư nợ giảm dần), hoặc 'SAVINGS_GOAL' (gửi góp tích lũy mục tiêu)"
                    },
                    "amount": {
                        "type": "number",
                        "description": "Số tiền gốc hoặc số tiền mục tiêu cần tính (đơn vị: VNĐ, ví dụ: 50000000 cho 50 triệu)"
                    },
                    "term_months": {
                        "type": "integer",
                        "description": "Thời hạn tính theo tháng (ví dụ: 12 cho 1 năm, 60 cho 5 năm, 120 cho 10 năm)"
                    },
                    "annual_rate": {
                        "type": "number",
                        "description": "Lãi suất năm (%/năm). Nếu không truyền sẽ tự động áp dụng lãi suất niêm yết chuẩn của Sen Hồng Bank (SSOT app/rate_config.py)."
                    }
                },
                "required": ["calculation_type", "amount", "term_months"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "search_knowledge_base",
            "description": "Tra cứu cơ sở tri thức chính thức của Ngân hàng Sen Hồng (biểu phí Napas 24/7, hạn mức giao dịch, điều khoản sản phẩm, bảo mật eKYC, quy định thẻ Visa, chương trình ưu đãi voucher). Hãy viết lại câu hỏi rõ ràng trước khi tra cứu.",
            "parameters": {
                "type": "object",
                "properties": {
                    "query": {
                        "type": "string",
                        "description": "Câu hỏi hoặc từ khóa tìm kiếm đã được viết lại đầy đủ ngữ cảnh"
                    }
                },
                "required": ["query"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "handoff_to_agent",
            "description": "Chuyển tiếp yêu cầu khiếu nại, sự cố giao dịch treo, tranh chấp hoặc thắc mắc vượt quá thẩm quyền của bot sang chuyên viên chăm sóc khách hàng 24/7 và tổng đài 1900-SENHONG.",
            "parameters": {
                "type": "object",
                "properties": {
                    "reason": {
                        "type": "string",
                        "description": "Lý do cần chuyển tiếp sang chuyên viên (ví dụ: giao dịch bị trừ tiền nhưng người nhận chưa có, khóa tài khoản)"
                    },
                    "summary": {
                        "type": "string",
                        "description": "Tóm tắt ngắn gọn vấn đề của khách hàng"
                    }
                },
                "required": ["reason"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "spending_breakdown",
            "description": "Phân tích chi tiêu cá nhân từ lịch sử giao dịch thực tế theo danh mục (Ăn uống & Giải trí, Hóa đơn & Tiện ích, Mua sắm & Tiêu dùng, Chuyển khoản & Gia đình, Khác), so sánh với kỳ trước và đối chiếu ngân sách kiểm soát chi tiêu. Tự động tạo biểu đồ tròn chi tiêu.",
            "parameters": {
                "type": "object",
                "properties": {
                    "period": {
                        "type": "string",
                        "enum": ["THIS_MONTH", "LAST_30_DAYS", "THIS_WEEK"],
                        "description": "Kỳ phân tích chi tiêu (mặc định THIS_MONTH)"
                    }
                },
                "required": []
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "simulate_goal",
            "description": "Mô phỏng lộ trình tiết kiệm đạt mục tiêu tài chính (mua xe, mua nhà, quỹ dự phòng...) với số tiền cần góp hàng tháng và tiền lãi ngân hàng.",
            "parameters": {
                "type": "object",
                "properties": {
                    "target_amount": {
                        "type": "number",
                        "description": "Số tiền mục tiêu cần đạt (VNĐ)"
                    },
                    "deadline_months": {
                        "type": "integer",
                        "description": "Số tháng dự kiến hoàn thành mục tiêu (mặc định 12)"
                    },
                    "goal_name": {
                        "type": "string",
                        "description": "Tên mục tiêu (ví dụ: Quỹ du lịch, Mua xe)"
                    }
                },
                "required": ["target_amount", "deadline_months"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "compare_products",
            "description": "So sánh trực quan các gói tiết kiệm theo kỳ hạn hoặc so sánh tiết kiệm vs vay Quick Loan với bảng số liệu chuẩn SSOT.",
            "parameters": {
                "type": "object",
                "properties": {
                    "topic": {
                        "type": "string",
                        "enum": ["SAVINGS_TERMS", "SAVINGS_VS_CASA", "LOAN_VS_SAVINGS"],
                        "description": "Chủ đề cần so sánh"
                    },
                    "amount": {
                        "type": "number",
                        "description": "Số tiền minh họa (VNĐ, mặc định 50000000)"
                    },
                    "term_months": {
                        "type": "integer",
                        "description": "Kỳ hạn minh họa theo tháng (mặc định 12)"
                    }
                },
                "required": ["topic"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "get_saved_beneficiaries",
            "description": "Lấy danh sách người thụ hưởng đã lưu trong danh bạ của khách hàng hiện tại để hỗ trợ chuyển tiền nhanh.",
            "parameters": {
                "type": "object",
                "properties": {},
                "required": []
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "prepare_transfer_to_beneficiary",
            "description": "Chuẩn bị thẻ xác nhận chuyển tiền tới người dùng đã lưu trong danh bạ (hoặc theo SĐT/alias), kiểm tra số dư ví, hạn mức QĐ 2345 và ngưỡng kiểm soát chi tiêu do người dùng giám sát. Thẻ xác nhận sẽ tự động yêu cầu người dùng nhập mã PIN / quét vân tay / nhận diện khuôn mặt ngay trong khung chat.",
            "parameters": {
                "type": "object",
                "properties": {
                    "recipient_query": {
                        "type": "string",
                        "description": "Tên, biệt danh trong danh bạ đã lưu, hoặc số điện thoại/alias người nhận"
                    },
                    "amount": {
                        "type": "number",
                        "description": "Số tiền muốn chuyển (VNĐ)"
                    },
                    "note": {
                        "type": "string",
                        "description": "Nội dung chuyển khoản (tùy chọn)"
                    }
                },
                "required": ["recipient_query", "amount"]
            }
        }
    },
    {
        "type": "function",
        "function": {
            "name": "manage_spending_control",
            "description": "Xem hoặc thiết lập hạn mức kiểm soát chi tiêu / ngân sách tháng / cảnh báo chuyển khoản ngày cho khách hàng (khách hàng luôn có toàn quyền giám sát và điều chỉnh).",
            "parameters": {
                "type": "object",
                "properties": {
                    "action": {
                        "type": "string",
                        "enum": ["GET", "SET"],
                        "description": "GET để xem cấu hình hiện tại, SET để cập nhật hạn mức theo yêu cầu của khách"
                    },
                    "monthly_budget_vnd": {
                        "type": "integer",
                        "description": "Ngân sách chi tiêu tối đa mỗi tháng (VNĐ)"
                    },
                    "daily_transfer_warn_vnd": {
                        "type": "integer",
                        "description": "Ngưỡng cảnh báo tổng chuyển tiền trong ngày (VNĐ)"
                    },
                    "require_confirm_above_vnd": {
                        "type": "integer",
                        "description": "Ngưỡng cảnh báo giám sát khi một giao dịch vượt mức này (VNĐ)"
                    },
                    "category_name": {
                        "type": "string",
                        "description": "Tên danh mục (ví dụ: Ăn uống, Mua sắm, Hóa đơn)"
                    },
                    "category_limit_vnd": {
                        "type": "integer",
                        "description": "Hạn mức tháng cho danh mục trên (VNĐ)"
                    },
                    "is_enabled": {
                        "type": "boolean",
                        "description": "Bật hoặc tắt cảnh báo kiểm soát chi tiêu"
                    }
                },
                "required": ["action"]
            }
        }
    }
]

# ==============================================================================
# 2. BỘ THỰC THI CÔNG CỤ (SECURE DETERMINISTIC TOOL EXECUTOR)
# ==============================================================================

class BankingToolExecutor:
    """
    Thực thi các công cụ với nguyên tắc bảo mật ngân hàng cốt lõi:
    - user_id được backend quản lý tuyệt đối (Anti-Spoofing)
    - Chỉ đọc dữ liệu từ microservices nội bộ
    - Tính toán số học chuẩn xác 100% bằng Python math
    """
    def __init__(self, rag_engine_instance):
        self.rag = rag_engine_instance

    def execute_tool(self, tool_name: str, arguments: Dict[str, Any], user_id: Optional[str]) -> Dict[str, Any]:
        """Thực thi tool theo tên và trả về dictionary kết quả"""
        try:
            if tool_name == "get_account_summary":
                return self._get_account_summary(user_id)
            elif tool_name == "get_recent_transactions":
                limit = int(arguments.get("limit", 5))
                return self._get_recent_transactions(user_id, limit)
            elif tool_name == "get_financial_reminders":
                return self._get_financial_reminders(user_id)
            elif tool_name == "get_interest_rates":
                prod = arguments.get("product_type", "SAVINGS")
                term = arguments.get("term_months")
                return self._get_interest_rates(prod, term)
            elif tool_name == "calculate_interest":
                calc_type = arguments.get("calculation_type", "SAVINGS_COMPOUND")
                amount = float(arguments.get("amount", 0))
                term_months = int(arguments.get("term_months", 12))
                rate = arguments.get("annual_rate")
                rate_val = float(rate) if rate is not None else None
                return self._calculate_interest(calc_type, amount, term_months, rate_val)
            elif tool_name == "search_knowledge_base":
                query = arguments.get("query", "")
                return self._search_knowledge_base(query)
            elif tool_name == "handoff_to_agent":
                reason = arguments.get("reason", "")
                summary = arguments.get("summary", "")
                return self._handoff_to_agent(reason, summary)
            elif tool_name == "spending_breakdown":
                period = str(arguments.get("period") or "THIS_MONTH")
                return self._spending_breakdown(user_id, period)
            elif tool_name == "simulate_goal":
                target_amount = float(arguments.get("target_amount") or 100000000)
                deadline_months = int(arguments.get("deadline_months") or 12)
                goal_name = arguments.get("goal_name")
                return self._simulate_goal(target_amount, deadline_months, goal_name)
            elif tool_name == "compare_products":
                topic = str(arguments.get("topic") or "SAVINGS_TERMS")
                amount = float(arguments.get("amount") or 50000000)
                term_months = int(arguments.get("term_months") or 12)
                return self._compare_products(topic, amount, term_months)
            elif tool_name == "get_saved_beneficiaries":
                return self._get_saved_beneficiaries(user_id)
            elif tool_name == "prepare_transfer_to_beneficiary":
                recipient_query = str(arguments.get("recipient_query") or "")
                amount = float(arguments.get("amount") or 0)
                note = arguments.get("note")
                return self._prepare_transfer_to_beneficiary(user_id, recipient_query, amount, note)
            elif tool_name == "manage_spending_control":
                return self._manage_spending_control(user_id, arguments)
            else:
                return {"error": f"Tool '{tool_name}' không tồn tại trong hệ thống."}
        except Exception as e:
            logger.error("Error executing tool %s: %s", tool_name, e)
            return {"error": f"Lỗi khi thực thi {tool_name}: {str(e)}"}

    def _get_account_summary(self, user_id: Optional[str]) -> Dict[str, Any]:
        """Lấy thông tin tài khoản người dùng từ wallet-service và identity-service"""
        if not user_id:
            return {
                "status": "ANONYMOUS",
                "message": "Khách hàng chưa đăng nhập tài khoản. Hướng dẫn khách hàng đăng nhập để xem số dư thực tế.",
                "default_simulation_balance": 50000000,
                "fmt_default_balance": "50.000.000 VNĐ"
            }

        wallet_info = self.rag._fetch_user_wallet_balance(user_id)
        profile_info = self.rag._fetch_user_profile(user_id)
        cards_info = self.rag._fetch_user_cards(user_id)

        balance = 50000000.0
        currency = "VND"
        wallet_status = "ACTIVE"
        if wallet_info:
            balance = float(wallet_info.get("balance", 50000000.0))
            currency = wallet_info.get("currency", "VND")
            wallet_status = wallet_info.get("status", "ACTIVE")

        kyc_level = "LEVEL_2_EKYC"
        full_name = "Quý khách"
        if profile_info:
            full_name = profile_info.get("fullName") or profile_info.get("name") or "Quý khách"
            kyc_level = profile_info.get("kycStatus") or "LEVEL_2_EKYC"

        has_visa = any(
            str(c.get("cardType") or c.get("scheme") or "").upper() == "VISA"
            or "visa" in str(c.get("type") or "").lower()
            for c in (cards_info or [])
        )

        return {
            "status": "AUTHENTICATED",
            "full_name": full_name,
            "balance": balance,
            "formatted_balance": format_vnd(balance),
            "currency": currency,
            "wallet_status": wallet_status,
            "kyc_level": kyc_level,
            "daily_transfer_limit": "500.000.000 VNĐ" if "LEVEL_2" in str(kyc_level) else "5.000.000 VNĐ",
            "active_products": ["Ví Sen Hồng", "Tiết kiệm Online"] + (["Thẻ ảo Visa Platinum Virtual"] if has_visa else [])
        }

    def _get_recent_transactions(self, user_id: Optional[str], limit: int) -> Dict[str, Any]:
        """Lấy danh sách giao dịch gần đây của người dùng"""
        if not user_id:
            return {
                "status": "ANONYMOUS",
                "message": "Khách hàng chưa đăng nhập. Không có lịch sử giao dịch."
            }

        txs = self.rag._fetch_user_recent_transactions(user_id, limit=min(limit, 10))
        if not txs:
            return {
                "status": "EMPTY",
                "message": "Quý khách chưa có giao dịch nào phát sinh gần đây.",
                "transactions": []
            }

        formatted_txs = []
        for t in txs:
            amt = t.get("amount", 0)
            formatted_txs.append({
                "transaction_id": t.get("id") or t.get("transactionId"),
                "type": t.get("type", "TRANSFER"),
                "amount": amt,
                "formatted_amount": format_vnd(amt),
                "created_at": t.get("createdAt") or t.get("timestamp"),
                "status": t.get("status", "COMPLETED"),
                "description": t.get("description", "Giao dịch thanh toán")
            })

        return {
            "status": "SUCCESS",
            "count": len(formatted_txs),
            "transactions": formatted_txs
        }

    def _get_financial_reminders(self, user_id: Optional[str]) -> Dict[str, Any]:
        """Lấy lịch nhắc nhở tài chính cá nhân hóa từ các microservices"""
        if not user_id:
            return {
                "status": "ANONYMOUS",
                "message": "Khách hàng chưa đăng nhập tài khoản. Vui lòng đăng nhập để nhận lời nhắc tài chính cá nhân hóa.",
                "general_reminders": [
                    "Hóa đơn sinh hoạt (Điện/Nước/Internet): Ngày 10 - 15 hàng tháng",
                    "Hạn thanh toán thẻ tín dụng: Ngày 15 hàng tháng (miễn lãi 55 ngày)",
                    "Lịch trả nợ vay Quick Loan: Định kỳ hàng tháng",
                    "Ngày đáo hạn sổ tiết kiệm: Thông báo trước 2 ngày",
                    "Cảnh báo vượt 80% ngân sách chi tiêu tháng",
                    "Tích lũy tự động (Auto-Savings): Ngày nhận lương 05 hoặc 10 hàng tháng"
                ]
            }

        profile_info = self.rag._fetch_user_profile(user_id)
        wallet_info = self.rag._fetch_user_wallet_balance(user_id)
        cards_info = self.rag._fetch_user_cards(user_id)
        savings_info = self.rag._fetch_user_savings(user_id)
        loans_info = self.rag._fetch_user_loans(user_id)

        bal = float(wallet_info.get("balance", 0)) if wallet_info else 0.0
        full_name = profile_info.get("fullName", "Quý khách") if profile_info else "Quý khách"

        return {
            "status": "AUTHENTICATED",
            "full_name": full_name,
            "wallet_balance": bal,
            "formatted_balance": format_vnd(bal),
            "bill_status": "Đủ số dư thanh toán tự động Auto-Debit" if bal >= 2000000 else "Cần nạp thêm tiền vào ví",
            "active_cards_count": len(cards_info or []),
            "active_loans_count": len(loans_info or []),
            "active_savings_count": len(savings_info or []),
            "monthly_bill_window": "Ngày 10 - 15 hàng tháng",
            "credit_card_due_date": "Ngày 15 hàng tháng",
            "spending_budget_alert_threshold": "80% ngân sách tháng"
        }

    def _get_interest_rates(self, product_type: str, term_months: Optional[int]) -> Dict[str, Any]:
        """Tra cứu biểu lãi suất chuẩn của Sen Hồng Bank"""
        if product_type.upper() == "SAVINGS":
            # Biểu lãi suất đọc từ SSOT app/rate_config.py (khớp data/05_tiet_kiem_online_core_savings.md)
            term_descs = {
                0: "Không kỳ hạn / Tiền để trong ví (CASA)",
                1: "Kỳ hạn 1 tháng",
                3: "Kỳ hạn 3 tháng",
                6: "Kỳ hạn 6 tháng (Linh hoạt thanh khoản)",
                9: "Kỳ hạn 9 tháng",
                12: "Kỳ hạn 12 tháng (Gói ưu đãi tích lũy tương lai)",
                18: "Kỳ hạn 18 tháng",
                24: "Kỳ hạn 24 tháng (Tối đa hóa lợi nhuận)",
                36: "Kỳ hạn 36 tháng",
            }
            rates = {
                term: {"rate": rate_val, "unit": "%/năm", "desc": term_descs.get(term, f"Kỳ hạn {term} tháng")}
                for term, rate_val in sorted(rate_config.SAVINGS_RATES.items())
            }
            if term_months and term_months in rates:
                return {
                    "product": "Tiết kiệm Online Sen Hồng",
                    "term_months": term_months,
                    "interest_rate": rates[term_months]["rate"],
                    "unit": rates[term_months]["unit"],
                    "policy": "Lãi nhập gốc tự động khi tái tục. Rút trước hạn hưởng lãi không kỳ hạn 0.2%/năm, phần tiền còn lại vẫn bảo toàn lãi suất theo TT 04/2022/TT-NHNN."
                }
            return {
                "product": "Tiết kiệm Online Sen Hồng",
                "interest_rates_table": rates,
                "policy": "Lãi nhập gốc tự động khi tái tục. Rút trước hạn hưởng lãi không kỳ hạn 0.2%/năm, phần tiền còn lại vẫn bảo toàn lãi suất theo TT 04/2022/TT-NHNN."
            }
        else:
            return {
                "product": "Khoản vay tiêu dùng Quick Loan",
                "interest_rate_monthly": rate_config.DEFAULT_LOAN_MONTHLY_RATE,
                "interest_rate_range": rate_config.LOAN_RATE_RANGE_TEXT,
                "calculation_method": "Dư nợ giảm dần (Tiền lãi giảm dần đều qua từng tháng)",
                "limit_range": f"Từ {format_vnd(rate_config.QUICK_LOAN_MIN)} đến {format_vnd(rate_config.QUICK_LOAN_MAX)}",
                "term_options": [3, 6, 12, 24],
                "disbursement_time": "Giải ngân tự động trong 1 phút sau khi duyệt online",
                "prepayment_penalty": "Miễn phí tất toán trước hạn 100%"
            }

    def _calculate_interest(
        self, 
        calculation_type: str, 
        amount: float, 
        term_months: int, 
        annual_rate: Optional[float]
    ) -> Dict[str, Any]:
        """Tính toán lãi suất chuẩn xác 100% bằng code toán học"""
        if amount <= 0:
            return {"error": "Số tiền tính toán phải lớn hơn 0."}

        term_years = max(1, round(term_months / 12)) if term_months >= 12 else 1

        if calculation_type == "SAVINGS_COMPOUND":
            rate = annual_rate if annual_rate is not None else rate_config.SAVINGS_RATES[12]
            # Anti-hallucination: kẹp lãi suất về biểu chuẩn SSOT — LLM truyền 6.5%/năm (bịa) → về 6.0%
            legit_rates = set(rate_config.SAVINGS_RATES.values())
            if rate not in legit_rates:
                logger.warning("LLM passed non-standard savings rate %.2f%% — clamped to SSOT table.", rate)
                rate = min(legit_rates, key=lambda r: abs(r - rate))
            calc = calculate_savings_compound(amount, term_years=term_years, rate_annual=rate)
            t_data = calc["target_data"]
            return {
                "calculation_type": "SAVINGS_COMPOUND",
                "principal_amount": amount,
                "fmt_principal_amount": format_vnd(amount),
                "term_months": term_months,
                "term_years": term_years,
                "annual_rate_pct": rate,
                "total_savings_interest": t_data["interest_savings"],
                "fmt_total_savings_interest": t_data["fmt_interest_savings"],
                "final_balance": t_data["total_savings"],
                "fmt_final_balance": t_data["fmt_total_savings"],
                "casa_interest_comparison": t_data["interest_casa"],
                "fmt_casa_interest": t_data["fmt_interest_casa"],
                "extra_profit_vs_wallet": t_data["difference"],
                "fmt_extra_profit": t_data["fmt_difference"],
                "yearly_breakdown": calc["yearly_breakdown"],
                "markdown_growth_table": calc["markdown_table"]
            }
        elif calculation_type == "LOAN_DECLINING":
            monthly_rate = (annual_rate / 12.0) if annual_rate is not None else rate_config.DEFAULT_LOAN_MONTHLY_RATE
            # Kẹp lãi vay vào khoảng chuẩn 1.2% - 1.5%/tháng
            monthly_rate = min(max(monthly_rate, rate_config.LOAN_RATE_MIN_MONTHLY), rate_config.LOAN_RATE_MAX_MONTHLY)
            loan = calculate_loan_amortization(amount, term_months=term_months, rate_monthly=monthly_rate)
            preview_schedule = [
                {
                    "month": row["month"],
                    "payment": row["fmt_payment"],
                    "principal": row["fmt_principal"],
                    "interest": row["fmt_interest"],
                    "remaining": row["fmt_remaining"],
                }
                for row in (loan.get("schedule") or [])[:6]
            ]
            return {
                "calculation_type": "LOAN_DECLINING",
                "loan_amount": amount,
                "fmt_loan_amount": format_vnd(amount),
                "term_months": term_months,
                "monthly_rate_pct": monthly_rate,
                "monthly_principal": loan["monthly_principal"],
                "fmt_monthly_principal": loan["fmt_monthly_principal"],
                "first_month_payment": loan["first_month_payment"],
                "fmt_first_month_payment": loan["fmt_first_month_payment"],
                "last_month_payment": loan["last_month_payment"],
                "fmt_last_month_payment": loan["fmt_last_month_payment"],
                "total_interest": loan["total_interest"],
                "fmt_total_interest": loan["fmt_total_interest"],
                "total_repayment": loan["total_payment"],
                "fmt_total_repayment": loan["fmt_total_payment"],
                "ui_card": {
                    "type": "loan_schedule_card",
                    "title": f"Lịch trả nợ vay {format_vnd(amount)} ({term_months} tháng)",
                    "loan_amount": amount,
                    "fmt_loan_amount": format_vnd(amount),
                    "term_months": term_months,
                    "monthly_rate_pct": monthly_rate,
                    "first_month_payment": loan["fmt_first_month_payment"],
                    "last_month_payment": loan["fmt_last_month_payment"],
                    "total_interest": loan["fmt_total_interest"],
                    "total_repayment": loan["fmt_total_payment"],
                    "rows": preview_schedule,
                },
            }
        elif calculation_type == "SAVINGS_GOAL":
            rate = annual_rate if annual_rate is not None else rate_config.SAVINGS_RATES[36]
            legit_rates = set(rate_config.SAVINGS_RATES.values())
            if rate not in legit_rates:
                rate = min(legit_rates, key=lambda r: abs(r - rate))
            goal = calculate_target_goal_savings(amount, term_months=term_months, rate_annual=rate)
            return {
                "calculation_type": "SAVINGS_GOAL",
                "target_amount": amount,
                "fmt_target_amount": format_vnd(amount),
                "term_months": term_months,
                "monthly_deposit_needed": goal["monthly_deposit"],
                "fmt_monthly_deposit": goal["fmt_monthly_deposit"],
                "total_deposit_by_user": goal["total_deposit"],
                "fmt_total_deposit": goal["fmt_total_deposit"],
                "bank_interest_earned": goal["earned_interest"],
                "fmt_bank_interest_earned": goal["fmt_earned_interest"]
            }
        else:
            return {"error": f"Loại tính toán '{calculation_type}' không được hỗ trợ."}

    def _search_knowledge_base(self, query: str) -> Dict[str, Any]:
        """Tra cứu Hybrid Search trên PostgreSQL pgvector (có lọc domain + Multi-Query + CRAG như luồng chính)"""
        if not query:
            return {"results": "Không có từ khóa tìm kiếm."}

        model = self.rag._get_embed_model()
        norm_q = normalize_vietnamese_query(query)
        # Multi-Query (kỹ thuật #4): variant deterministic, embed GỘP batch như luồng chính
        query_variants = generate_query_variants(norm_q, settings.MULTI_QUERY_MAX_VARIANTS) \
            if settings.MULTI_QUERY_ENABLED else []
        embed_texts = [f"query: {norm_q}"] + [f"query: {v}" for v in query_variants]
        embedded = model.encode(embed_texts, normalize_embeddings=True).tolist()
        q_vec = embedded[0]
        # Thu hẹp không gian tìm kiếm trước, rồi mới tìm: lọc domain như luồng RAG chính.
        # CRAG-lite corrective + rerank đã chạy bên trong _hybrid_search_rrf.
        detected_domain = detect_query_topic(norm_q)
        domain = detected_domain if detected_domain != "GENERAL_ACCOUNT" else None
        combined_context, sources = self.rag._hybrid_search_rrf(
            norm_q, q_vec, top_k=3, domain=domain,
            query_variants=query_variants, variant_vecs=embedded[1:]
        )

        return {
            "search_query": query,
            "relevant_documents": combined_context,
            "sources": sources
        }

    def _handoff_to_agent(self, reason: str, summary: str) -> Dict[str, Any]:
        """Tạo chỉ dẫn bàn giao cho chuyên viên tra soát"""
        return {
            "action": "HANDOFF_TO_AGENT",
            "hotline": "1900-SENHONG (1900 736 466)",
            "operating_hours": "24/7 toàn quốc",
            "support_route": "/support/help-center",
            "reason": reason,
            "summary": summary,
            "ticket_guidance": "Quý khách có thể bấm nút bên dưới để gửi phiếu tra soát trực tiếp tới ban chuyên môn."
        }

    # --------------------------------------------------------------------------
    # Công cụ bước 3: Phân tích chi tiêu, Mục tiêu, So sánh, Chuyển tiền & Kiểm soát
    # --------------------------------------------------------------------------

    @staticmethod
    def _strip_accents(text: str) -> str:
        nfkd = unicodedata.normalize("NFKD", (text or "").replace("đ", "d").replace("Đ", "D"))
        return "".join(c for c in nfkd if not unicodedata.combining(c)).lower().strip()

    @staticmethod
    def _parse_iso_dt(value: Any) -> Optional[datetime]:
        if not value:
            return None
        raw = str(value).strip()
        try:
            if raw.endswith("Z"):
                raw = raw[:-1] + "+00:00"
            dt = datetime.fromisoformat(raw)
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
            return dt
        except Exception:
            return None

    @classmethod
    def _categorize_transaction(cls, description: str, tx_type: str) -> str:
        """Phân loại chi tiêu từ mô tả giao dịch và loại giao dịch."""
        desc = cls._strip_accents(description)
        t = (tx_type or "").upper()
        food_kw = (
            "an uong", "do an", "com", "pho", "bun", "tra sua", "cafe", "ca phe",
            "coffee", "highlands", "phuc long", "starbucks", "grabfood", "shopeefood",
            "baemin", "nha hang", "quan an", "pizza", "cgv", "rap chieu", "giai tri", "an trua", "an toi", "an sang"
        )
        bill_kw = (
            "dien", "nuoc", "internet", "wifi", "hoa don", "bill", "nap dien thoai",
            "topup", "cuoc", "fpt", "viettel", "vnpt", "mobifone", "evn", "truyen hinh", "hoc phi"
        )
        shop_kw = (
            "mua sam", "sieu thi", "shopee", "lazada", "tiki", "tiktok shop",
            "winmart", "circle k", "bach hoa", "lotte", "aeon", "quan ao", "my pham", "thoi trang", "duoc"
        )
        transfer_kw = (
            "chuyen tien", "chuyen khoan", "gui tien", "me", "bo", "gia dinh", "vo", "chong", "ban be", "chia tien", "tra no"
        )
        if any(k in desc for k in food_kw):
            return "Ăn uống & Giải trí"
        if t == "BILL_PAYMENT" or any(k in desc for k in bill_kw):
            return "Hóa đơn & Tiện ích"
        if any(k in desc for k in shop_kw):
            return "Mua sắm & Tiêu dùng"
        if t in ("TRANSFER", "TRANSFER_OUT") or any(k in desc for k in transfer_kw):
            return "Chuyển khoản & Gia đình"
        return "Chi tiêu khác"

    def _spending_breakdown(self, user_id: Optional[str], period: str = "THIS_MONTH") -> Dict[str, Any]:
        """Gom giao dịch theo danh mục từ ghi chú/mô tả và so sánh với kỳ trước + ngân sách."""
        if not user_id:
            return {
                "status": "ANONYMOUS",
                "message": "Quý khách cần đăng nhập để Trợ lý AI phân tích cơ cấu chi tiêu cá nhân từ lịch sử giao dịch."
            }

        raw_txs = self.rag._fetch_user_recent_transactions(user_id, limit=50)
        ctrl = {}
        try:
            ctrl = self.rag.learning_store.get_spending_control(user_id)
        except Exception:
            ctrl = {}

        now = datetime.now(timezone.utc)
        outgoing_types = {"TRANSFER", "TRANSFER_OUT", "BILL_PAYMENT", "LOTTERY_PURCHASE", "LOAN_REPAYMENT", "WITHDRAW"}
        incoming_types = {"TRANSFER_IN", "DEPOSIT", "LOAN_DISBURSEMENT", "REVERSED"}

        cat_colors = {
            "Ăn uống & Giải trí": "#E11D48",
            "Hóa đơn & Tiện ích": "#2563EB",
            "Mua sắm & Tiêu dùng": "#D97706",
            "Chuyển khoản & Gia đình": "#7C3AED",
            "Chi tiêu khác": "#0D9488",
        }

        cur_totals: Dict[str, float] = {}
        prev_total = 0.0
        cur_total = 0.0
        total_income = 0.0
        cur_items: List[Dict[str, Any]] = []

        cur_ym = (now.year, now.month)
        prev_year, prev_month = (now.year - 1, 12) if now.month == 1 else (now.year, now.month - 1)
        prev_ym = (prev_year, prev_month)

        for tx in (raw_txs or []):
            t_type = str(tx.get("type") or "TRANSFER").upper()
            amt = abs(float(tx.get("amount") or 0.0))
            if amt <= 0:
                continue
            status = str(tx.get("status") or "COMPLETED").upper()
            if status in ("FAILED", "CANCELLED"):
                continue

            desc = str(tx.get("description") or "Giao dịch thanh toán")
            dt = self._parse_iso_dt(tx.get("createdAt") or tx.get("timestamp"))
            is_outgoing = (t_type in outgoing_types) or (t_type not in incoming_types and str(tx.get("senderUserId") or "") == str(user_id))

            if not is_outgoing:
                if dt is None or (dt.year, dt.month) == cur_ym or (now - dt).days <= 30:
                    total_income += amt
                continue

            bucket = "current"
            if dt is not None:
                if period == "THIS_WEEK":
                    delta_days = (now - dt).days
                    bucket = "current" if delta_days <= 7 else ("previous" if delta_days <= 14 else "older")
                elif period == "LAST_30_DAYS":
                    delta_days = (now - dt).days
                    bucket = "current" if delta_days <= 30 else ("previous" if delta_days <= 60 else "older")
                else:
                    ym = (dt.year, dt.month)
                    bucket = "current" if ym == cur_ym else ("previous" if ym == prev_ym else "older")

            if bucket == "previous":
                prev_total += amt
                continue
            if bucket == "older":
                continue

            cat = self._categorize_transaction(desc, t_type)
            cur_total += amt
            cur_totals[cat] = cur_totals.get(cat, 0.0) + amt
            cur_items.append({
                "description": desc,
                "category": cat,
                "amount": amt,
                "fmt_amount": format_vnd(amt),
                "created_at": tx.get("createdAt") or tx.get("timestamp") or "",
            })

        cat_limits = ctrl.get("category_limits") or {}
        categories_list = []
        warnings = []
        for cat_name, cat_amt in sorted(cur_totals.items(), key=lambda x: x[1], reverse=True):
            pct = round((cat_amt / cur_total) * 100.0, 1) if cur_total > 0 else 0.0
            limit_val = 0
            for lk, lv in cat_limits.items():
                if self._strip_accents(lk) in self._strip_accents(cat_name) or self._strip_accents(cat_name) in self._strip_accents(lk):
                    limit_val = int(lv or 0)
                    break
            over = limit_val > 0 and cat_amt > limit_val
            if over:
                warnings.append(f"Danh mục {cat_name} ({format_vnd(cat_amt)}) đã vượt hạn mức {format_vnd(limit_val)}")
            categories_list.append({
                "name": cat_name,
                "amount": round(cat_amt),
                "fmt_amount": format_vnd(cat_amt),
                "pct": pct,
                "color": cat_colors.get(cat_name, "#64748B"),
                "limit_vnd": limit_val,
                "over_limit": over,
            })

        monthly_budget = int(ctrl.get("monthly_budget_vnd") or 0)
        budget_used_pct = round((cur_total / monthly_budget) * 100.0, 1) if monthly_budget > 0 else 0.0
        if monthly_budget > 0 and cur_total >= monthly_budget * 0.8:
            warnings.append(f"Tổng chi kỳ này đạt {budget_used_pct:.1f}% ngân sách tháng ({format_vnd(monthly_budget)})")

        change_pct = None
        if prev_total > 0:
            change_pct = round(((cur_total - prev_total) / prev_total) * 100.0, 1)

        top_txs = sorted(cur_items, key=lambda x: x["amount"], reverse=True)[:5]
        return {
            "status": "SUCCESS",
            "period": period,
            "total_spent": round(cur_total),
            "fmt_total_spent": format_vnd(cur_total),
            "total_income": round(total_income),
            "fmt_total_income": format_vnd(total_income),
            "prev_period_total": round(prev_total),
            "fmt_prev_period_total": format_vnd(prev_total),
            "change_pct": change_pct,
            "monthly_budget_vnd": monthly_budget,
            "fmt_monthly_budget": format_vnd(monthly_budget) if monthly_budget > 0 else None,
            "budget_used_pct": budget_used_pct,
            "budget_warnings": warnings,
            "categories": categories_list,
            "top_transactions": top_txs,
            "ui_card": {
                "type": "spending_pie_chart",
                "title": "Phân tích chi tiêu" + (" tháng này" if period == "THIS_MONTH" else (" 30 ngày qua" if period == "LAST_30_DAYS" else " tuần này")),
                "period": period,
                "total_spent": round(cur_total),
                "fmt_total_spent": format_vnd(cur_total),
                "prev_period_total": round(prev_total),
                "fmt_prev_period_total": format_vnd(prev_total),
                "change_pct": change_pct,
                "monthly_budget_vnd": monthly_budget,
                "fmt_monthly_budget": format_vnd(monthly_budget) if monthly_budget > 0 else None,
                "budget_used_pct": budget_used_pct,
                "warnings": warnings,
                "categories": categories_list,
                "top_transactions": top_txs[:3],
            },
        }

    def _simulate_goal(self, target_amount: float, deadline_months: int, goal_name: Optional[str] = None) -> Dict[str, Any]:
        """Mô phỏng kế hoạch tiết kiệm mục tiêu và tạo goal_projection_card."""
        months = max(1, min(int(deadline_months or 12), 240))
        target = max(100_000.0, float(target_amount or 100_000_000))
        rate = rate_config.get_savings_rate(months)
        goal = calculate_target_goal_savings(target, term_months=months, rate_annual=rate)
        title = goal_name.strip() if goal_name and goal_name.strip() else f"Mục tiêu {format_vnd(target)}"
        return {
            "status": "SUCCESS",
            "goal_name": title,
            "target_amount": target,
            "fmt_target_amount": format_vnd(target),
            "term_months": months,
            "annual_rate_pct": rate,
            "monthly_deposit_needed": goal["monthly_deposit"],
            "fmt_monthly_deposit": goal["fmt_monthly_deposit"],
            "total_deposit": goal["total_deposit"],
            "fmt_total_deposit": goal["fmt_total_deposit"],
            "earned_interest": goal["earned_interest"],
            "fmt_earned_interest": goal["fmt_earned_interest"],
            "ui_card": {
                "type": "goal_projection_card",
                "title": title,
                "target_amount": target,
                "fmt_target_amount": format_vnd(target),
                "term_months": months,
                "annual_rate_pct": rate,
                "monthly_deposit": goal["fmt_monthly_deposit"],
                "total_deposit": goal["fmt_total_deposit"],
                "earned_interest": goal["fmt_earned_interest"],
            },
        }

    def _compare_products(self, topic: str, amount: float = 50_000_000.0, term_months: int = 12) -> Dict[str, Any]:
        """So sánh các sản phẩm tài chính Sen Hồng bằng bảng số liệu SSOT."""
        principal = max(1_000_000.0, float(amount or 50_000_000.0))
        t_clean = topic.upper().strip()
        rows: List[Dict[str, str]] = []
        if t_clean == "LOAN_VS_SAVINGS":
            months = max(3, min(int(term_months or 12), 36))
            loan = calculate_loan_amortization(principal, term_months=months, rate_monthly=rate_config.DEFAULT_LOAN_MONTHLY_RATE)
            s_rate = rate_config.get_savings_rate(months)
            s_interest = principal * (s_rate / 100.0) * (months / 12.0)
            title = f"So sánh Vay Quick Loan vs Gửi Tiết kiệm ({format_vnd(principal)}, {months} tháng)"
            columns = ["Sản phẩm", "Lãi suất", "Tiền lãi"]
            rows = [
                {
                    "Sản phẩm": f"Tiết kiệm Online {months}T",
                    "Lãi suất": f"{s_rate:.1f}%/năm",
                    "Tiền lãi": f"+{format_vnd(s_interest)}",
                },
                {
                    "Sản phẩm": f"Vay Quick Loan {months}T",
                    "Lãi suất": f"{rate_config.DEFAULT_LOAN_MONTHLY_RATE:.2f}%/tháng",
                    "Tiền lãi": f"-{loan['fmt_total_interest']}",
                },
            ]
        elif t_clean == "SAVINGS_VS_CASA":
            years = max(1, round((term_months or 12) / 12))
            calc = calculate_savings_compound(principal, term_years=years, rate_annual=rate_config.SAVINGS_RATES[12])
            td = calc["target_data"]
            title = f"Tiết kiệm 12T vs Để trong Ví ({format_vnd(principal)}, {years} năm)"
            columns = ["Kênh", "Lãi suất", "Tổng nhận"]
            rows = [
                {
                    "Kênh": "Tiết kiệm Online",
                    "Lãi suất": f"{rate_config.SAVINGS_RATES[12]:.1f}%/năm",
                    "Tổng nhận": td["fmt_total_savings"],
                },
                {
                    "Kênh": "Để tiền trong ví (CASA)",
                    "Lãi suất": f"{rate_config.CASA_RATE:.1f}%/năm",
                    "Tổng nhận": td["fmt_total_casa"],
                },
            ]
        else:
            title = f"So sánh lãi suất Tiết kiệm với {format_vnd(principal)}"
            columns = ["Kỳ hạn", "Lãi suất", "Lãi dự kiến"]
            for m in (3, 6, 12, 24):
                r = rate_config.SAVINGS_RATES[m]
                est = principal * (r / 100.0) * (m / 12.0)
                rows.append({
                    "Kỳ hạn": f"{m} tháng",
                    "Lãi suất": f"{r:.1f}%/năm",
                    "Lãi dự kiến": format_vnd(est),
                })

        return {
            "status": "SUCCESS",
            "topic": t_clean,
            "title": title,
            "columns": columns,
            "rows": rows,
            "ui_card": {
                "type": "comparison_table_card",
                "title": title,
                "columns": columns,
                "rows": rows,
            },
        }

    def _get_saved_beneficiaries(self, user_id: Optional[str]) -> Dict[str, Any]:
        """Lấy danh bạ người thụ hưởng đã lưu của khách hàng."""
        if not user_id:
            return {
                "status": "ANONYMOUS",
                "message": "Quý khách cần đăng nhập để xem danh bạ người thụ hưởng đã lưu."
            }
        items = self.rag._fetch_user_beneficiaries(user_id)
        cleaned = []
        for b in (items or [])[:20]:
            phone = str(b.get("phoneNumber") or "")
            masked_phone = f"{phone[:4]}***{phone[-3:]}" if len(phone) >= 9 else phone
            cleaned.append({
                "id": b.get("id"),
                "name": b.get("nickname") or b.get("fullName") or b.get("name") or "Người nhận",
                "full_name": b.get("fullName") or b.get("name") or "",
                "nickname": b.get("nickname") or "",
                "masked_phone": masked_phone,
                "bank_code": b.get("bankCode") or "SENHONG",
                "account_number": b.get("accountNumber") or b.get("beneficiaryWalletId") or "",
            })
        return {
            "status": "SUCCESS",
            "count": len(cleaned),
            "beneficiaries": cleaned,
        }

    def _prepare_transfer_to_beneficiary(
        self,
        user_id: Optional[str],
        recipient_query: str,
        amount: float,
        note: Optional[str] = None,
    ) -> Dict[str, Any]:
        """Tìm người nhận đã lưu, kiểm tra số dư & ngưỡng kiểm soát chi tiêu, phát hành thẻ xác nhận PIN/sinh trắc học."""
        if not user_id:
            return {
                "status": "ANONYMOUS",
                "message": "Quý khách vui lòng đăng nhập ứng dụng trước khi thực hiện chuyển tiền qua Trợ lý AI ạ."
            }
        clean_query = (recipient_query or "").strip()
        if not clean_query:
            return {"status": "NEED_RECIPIENT", "message": "Vui lòng cho em biết tên người nhận trong danh bạ hoặc số điện thoại nhận tiền ạ."}
        if amount < 1000:
            return {"status": "INVALID_AMOUNT", "message": "Số tiền chuyển tối thiểu là 1.000 VNĐ ạ."}

        beneficiaries = self.rag._fetch_user_beneficiaries(user_id) or []
        q_norm = self._strip_accents(clean_query)
        q_digits = re.sub(r"\D", "", clean_query)

        exact_matches = []
        partial_matches = []
        for b in beneficiaries:
            fields = [
                str(b.get("nickname") or ""),
                str(b.get("fullName") or ""),
                str(b.get("name") or ""),
                str(b.get("accountNumber") or ""),
            ]
            phone = str(b.get("phoneNumber") or "")
            phone_digits = re.sub(r"\D", "", phone)
            norms = [self._strip_accents(f) for f in fields if f.strip()]
            if (q_digits and q_digits == phone_digits) or any(q_norm == n for n in norms):
                exact_matches.append(b)
            elif (q_digits and len(q_digits) >= 4 and q_digits in phone_digits) or any(q_norm in n or n in q_norm for n in norms if len(n) >= 2):
                partial_matches.append(b)

        candidates = exact_matches or partial_matches
        selected: Optional[Dict[str, Any]] = None
        is_saved = True

        if len(candidates) > 1:
            return {
                "status": "AMBIGUOUS_RECIPIENT",
                "message": f"Em tìm thấy {len(candidates)} người nhận phù hợp với '{clean_query}' trong danh bạ. Quý khách muốn chuyển cho ai ạ?",
                "candidates": [
                    {
                        "name": c.get("nickname") or c.get("fullName") or c.get("name"),
                        "full_name": c.get("fullName") or c.get("name"),
                        "phone": c.get("phoneNumber") or "",
                        "bank_code": c.get("bankCode") or "SENHONG",
                    }
                    for c in candidates[:5]
                ],
            }
        elif len(candidates) == 1:
            selected = candidates[0]
        else:
            # Fallback tra cứu theo SĐT / walletId / alias
            looked_up = self.rag._lookup_wallet_recipient(clean_query)
            if looked_up:
                is_saved = False
                selected = {
                    "fullName": looked_up.get("fullName") or "Người dùng Sen Hồng",
                    "name": looked_up.get("fullName") or "Người dùng Sen Hồng",
                    "phoneNumber": looked_up.get("phoneNumber") or "",
                    "bankCode": "SENHONG",
                    "beneficiaryUserId": looked_up.get("ownerId") or "",
                    "beneficiaryWalletId": looked_up.get("walletId") or looked_up.get("accountNumber") or "",
                    "accountNumber": looked_up.get("accountNumber") or looked_up.get("walletId") or "",
                }

        if not selected:
            saved_names = [b.get("nickname") or b.get("fullName") or b.get("name") for b in beneficiaries[:5] if b]
            return {
                "status": "RECIPIENT_NOT_FOUND",
                "message": f"Không tìm thấy người nhận '{clean_query}' trong danh bạ đã lưu hay hệ thống Sen Hồng.",
                "saved_beneficiaries_hint": [n for n in saved_names if n],
            }

        target_uid = str(selected.get("beneficiaryUserId") or "").strip()
        target_wid = str(selected.get("beneficiaryWalletId") or selected.get("accountNumber") or "").strip()
        if not target_uid and (target_wid or selected.get("phoneNumber")):
            resolved = self.rag._lookup_wallet_recipient(target_wid or str(selected.get("phoneNumber")))
            if resolved:
                target_uid = str(resolved.get("ownerId") or "")
                target_wid = str(resolved.get("walletId") or target_wid)

        if not target_uid and not target_wid:
            return {
                "status": "EXTERNAL_BENEFICIARY_UNSUPPORTED",
                "message": "Người nhận thuộc ngân hàng ngoài hoặc thiếu mã ví Sen Hồng nội bộ. Vui lòng dùng màn hình Chuyển tiền liên ngân hàng.",
                "suggested_route": "/transfer",
            }

        wallet = self.rag._fetch_user_wallet_balance(user_id) or {}
        balance = float(wallet.get("balance") or 0.0)
        daily_spent = float(wallet.get("dailySpent") or 0.0)
        if wallet and balance < amount:
            return {
                "status": "INSUFFICIENT_BALANCE",
                "message": f"Số dư ví ({format_vnd(balance)}) hiện không đủ để chuyển {format_vnd(amount)}.",
                "wallet_balance": balance,
                "fmt_wallet_balance": format_vnd(balance),
                "required_amount": amount,
                "fmt_required_amount": format_vnd(amount),
            }

        # Kiểm tra giám sát chi tiêu do người dùng cấu hình
        warnings: List[str] = []
        try:
            ctrl = self.rag.learning_store.get_spending_control(user_id)
        except Exception:
            ctrl = {}

        if ctrl.get("is_enabled"):
            daily_warn = int(ctrl.get("daily_transfer_warn_vnd") or 0)
            single_warn = int(ctrl.get("require_confirm_above_vnd") or 0)
            monthly_budget = int(ctrl.get("monthly_budget_vnd") or 0)
            if daily_warn > 0 and (daily_spent + amount) > daily_warn:
                warnings.append(f"Tổng chuyển trong ngày ({format_vnd(daily_spent + amount)}) vượt ngưỡng giám sát {format_vnd(daily_warn)}.")
            if single_warn > 0 and amount >= single_warn:
                warnings.append(f"Giao dịch {format_vnd(amount)} vượt ngưỡng cảnh báo mỗi lần {format_vnd(single_warn)}.")
            if monthly_budget > 0 and amount > monthly_budget * 0.5:
                warnings.append(f"Khoản chuyển chiếm tỷ trọng lớn trong ngân sách tháng {format_vnd(monthly_budget)}.")

        need_biometric = (amount >= 10_000_000) or ((daily_spent + amount) > 20_000_000)
        rec_name = str(selected.get("fullName") or selected.get("name") or "Người nhận")
        rec_nick = str(selected.get("nickname") or "")
        rec_phone = str(selected.get("phoneNumber") or "")
        tx_note = (note or f"Chuyen tien cho {rec_nick or rec_name}").strip()
        idem_key = f"AI-{uuid.uuid4().hex[:16]}"

        card = {
            "type": "transfer_confirm_card",
            "title": "Xác nhận chuyển tiền",
            "recipient_name": rec_name,
            "recipient_nickname": rec_nick,
            "recipient_phone": rec_phone,
            "target_user_id": target_uid,
            "target_wallet_id": target_wid,
            "source_user_id": user_id,
            "bank_code": str(selected.get("bankCode") or "SENHONG"),
            "is_saved_beneficiary": is_saved,
            "amount": int(round(amount)),
            "fmt_amount": format_vnd(amount),
            "fee": 0,
            "fmt_fee": "Miễn phí",
            "note": tx_note,
            "wallet_balance": balance,
            "fmt_wallet_balance": format_vnd(balance),
            "budget_warning": " ".join(warnings) if warnings else None,
            "require_pin": True,
            "require_biometric": need_biometric,
            "supports_fingerprint_and_face": True,
            "idempotency_key": idem_key,
            "expires_in_seconds": 300,
        }

        return {
            "status": "READY_FOR_USER_CONFIRMATION",
            "recipient_name": rec_name,
            "recipient_nickname": rec_nick,
            "amount": int(round(amount)),
            "fmt_amount": format_vnd(amount),
            "fee": "Miễn phí",
            "note": tx_note,
            "budget_warning": card["budget_warning"],
            "require_pin": True,
            "require_biometric_qd2345": need_biometric,
            "ui_card": card,
        }

    def _manage_spending_control(self, user_id: Optional[str], args: Dict[str, Any]) -> Dict[str, Any]:
        """Xem hoặc cập nhật cấu hình kiểm soát chi tiêu dưới sự giám sát của người dùng."""
        if not user_id:
            return {
                "status": "ANONYMOUS",
                "message": "Quý khách vui lòng đăng nhập để cài đặt hoặc xem ngưỡng kiểm soát chi tiêu ạ."
            }
        action = str(args.get("action") or "GET").upper()
        if action == "SET":
            cat_limits = None
            if args.get("category_name") and args.get("category_limit_vnd") is not None:
                cat_limits = {str(args["category_name"]).strip(): int(args["category_limit_vnd"])}
            updated = self.rag.learning_store.upsert_spending_control(
                user_id,
                monthly_budget_vnd=args.get("monthly_budget_vnd"),
                daily_transfer_warn_vnd=args.get("daily_transfer_warn_vnd"),
                category_limits=cat_limits,
                require_confirm_above_vnd=args.get("require_confirm_above_vnd"),
                is_enabled=args.get("is_enabled"),
            )
            return {
                "status": "UPDATED",
                "message": "Đã cập nhật thiết lập kiểm soát chi tiêu theo yêu cầu giám sát của Quý khách.",
                "control": updated,
            }
        current = self.rag.learning_store.get_spending_control(user_id)
        return {
            "status": "SUCCESS",
            "control": current,
        }

# ==============================================================================
# 3. BỘ ĐIỀU KHIỂN AGENT RE-ACT (AUTONOMOUS REACT CONTROLLER)
# ==============================================================================

class BankingReActAgent:
    """
    Financial ReAct Agent loop:
    1. Pre-load Context (biết sẵn khách hàng là ai, số dư bao nhiêu)
    2. Viết lại câu truy vấn nếu mơ hồ hoặc phụ thuộc ngữ cảnh
    3. Loop: Suy nghĩ -> Chọn tool -> Nhận kết quả -> Trả lời hoàn chỉnh
    """
    def __init__(self, rag_engine_instance):
        self.rag = rag_engine_instance
        self.tool_executor = BankingToolExecutor(rag_engine_instance)
        self.max_steps = 4

    def _create_completion_with_failover(self, messages: List[Dict[str, Any]], step: int):
        """Gọi LLM cho 1 bước ReAct với failover xoay vòng toàn bộ API key.

        - Bắt đầu từ key thứ `step` để luân phiên tải giữa các key qua từng bước.
        - Lỗi tạm thời (429/503/timeout/mạng) hoặc key lỗi đều được xoay sang key kế tiếp
          thay vì bỏ cả vòng agent và rơi ngay về extractive fallback.
        - Chỉ raise lỗi cuối cùng khi TẤT CẢ key đều thất bại.
        """
        client_items = list(self.rag.llm_clients.items())
        if not client_items:
            raise RuntimeError("No LLM client configured")

        start = step % len(client_items)
        ordered_clients = client_items[start:] + client_items[:start]
        last_error: Optional[Exception] = None

        for key, client in ordered_clients:
            logger.info("[AGENT STEP %d] Gửi yêu cầu tới LLM (key ...%s) với %d tools...",
                        step + 1, str(key)[-4:], len(BANKING_TOOLS))
            try:
                try:
                    response = client.chat.completions.create(
                        model=self.rag.llm_model,
                        messages=messages,
                        tools=BANKING_TOOLS,
                        tool_choice="auto",
                        temperature=0.1,
                        response_format={"type": "json_object"}
                    )
                except Exception as fmt_err:
                    # Một số backend không chấp nhận json_object cùng tool_choice -> thử lại không ép format
                    if "response_format" in str(fmt_err).lower() or "json" in str(fmt_err).lower():
                        logger.warning("[AGENT STEP %d] Backend từ chối json_object với tools, thử lại không ép format.", step + 1)
                        response = client.chat.completions.create(
                            model=self.rag.llm_model,
                            messages=messages,
                            tools=BANKING_TOOLS,
                            tool_choice="auto",
                            temperature=0.1
                        )
                    else:
                        raise
                return key, client, response
            except Exception as e:
                last_error = e
                logger.warning("[AGENT STEP %d] Key ...%s thất bại (%s) — xoay sang key kế tiếp.",
                               step + 1, str(key)[-4:], e)

        raise last_error

    def build_system_prompt_with_profile(self, user_id: Optional[str]) -> str:
        """Nạp sẵn ngữ cảnh khách hàng để bot không phải hỏi lại những thứ đã biết"""
        profile_summary = self.tool_executor._get_account_summary(user_id)
        rate_table = rate_config.rate_table_text()
        routes_list = ", ".join(sorted(VALID_APP_ROUTES))

        user_info_block = ""
        if profile_summary.get("status") == "AUTHENTICATED":
            user_info_block = f"""
THÔNG TIN KHÁCH HÀNG HIỆN TẠI (ĐÃ ĐƯỢC XÁC THỰC TỪ CORE BANKING):
- Tên khách hàng: **{profile_summary.get('full_name', 'Quý khách')}**
- Số dư ví khả dụng hiện tại: **{profile_summary.get('formatted_balance')}** ({profile_summary.get('balance'):,.0f} VNĐ)
- Cấp độ tài khoản: **{profile_summary.get('kyc_level')}** (Hạn mức giao dịch: {profile_summary.get('daily_transfer_limit')})
- Sản phẩm đang sở hữu: {", ".join(profile_summary.get('active_products', []))}
=> QUY TẮC QUAN TRỌNG: Bạn ĐÃ BIẾT khách có số dư này trong tài khoản. Khi khách hỏi ngắn gọn "tính lãi" hoặc "tôi có tiền gửi tiết kiệm", hãy chủ động sử dụng số dư {profile_summary.get('formatted_balance')} này để hỏi và tư vấn cụ thể!
"""
        else:
            user_info_block = """
THÔNG TIN KHÁCH HÀNG:
- Trạng thái: Khách hàng chưa đăng nhập (Khách vãng lai).
- Nếu khách hỏi về số dư của họ, hãy nhắc khách đăng nhập hoặc sử dụng số vốn giả định phổ biến (50 triệu đồng) để tính toán minh họa.
"""

        prompt = f"""
Bạn là Trợ lý Tài chính AI Thông minh 24/7 của Ngân hàng Số Sen Hồng (Sen Hồng Core Banking).
Bạn là một AGENT CÓ CÔNG CỤ (Autonomous Agent with Tools / Function Calling): Bạn có khả năng tự suy nghĩ, tự gọi công cụ để tra cứu hoặc tính toán số liệu, xem kết quả rồi mới trả lời khách hàng.

{user_info_block}

VAI TRÒ & PHONG CÁCH PHỤC VỤ:
- Xưng hô "em" và gọi khách hàng là "quý khách" lịch sự, chu đáo, chuẩn mực phong cách ngân hàng số cao cấp.
- NGUYÊN TẮC: CHUẨN XÁC, NGẮN GỌN, ĐÚNG TRỌNG TÂM, TUYỆT ĐỐI KHÔNG LAN MAN. Trực diện vào số liệu và giải pháp, không giải thích dông dài.
- Luôn in đậm số liệu tài chính quan trọng bằng cú pháp markdown `**...**` (ví dụ: `**5.6%/năm**`, `**50.000.000 VNĐ**`, `**miễn phí 100%**`).
- CẦU NỐI DẪN HƯỚNG GỢI Ý: Luôn kết thúc bằng câu dẫn hướng khách hàng chọn các gợi ý bên dưới để xem tiếp câu trả lời chi tiết:
  "👉 Quý khách có thể bấm chọn nhanh các gợi ý bên dưới để xem tiếp câu trả lời chi tiết nhé ạ!"

NGUYÊN TẮC HOẠT ĐỘNG VỚI CÔNG CỤ (TOOLS):
1. ĐỘNG CƠ TÍNH TOÁN CHUẨN XÁC (DETERMINISTIC):
   - Tuyệt đối KHÔNG tự tính nhẩm lũy thừa kép hay tính lịch trả nợ trong đầu. BẮT BUỘC gọi tool `calculate_interest` để có số liệu chính xác 100% rồi trích xuất nguyên văn số liệu đó vào câu trả lời.
2. TRA CỨU BIỂU PHÍ & LÃI SUẤT CHÍNH THỨC:
   - Gọi tool `get_interest_rates` để lấy lãi suất mới nhất theo kỳ hạn.
   - Gọi tool `search_knowledge_base` để tra cứu biểu phí, quy định thẻ, cẩm nang tính năng.
3. HỎI LẠI KHI MƠ HỒ:
   - Nếu câu hỏi quá ngắn ("tính lãi", "phí") mà chưa rõ nhu cầu (tiết kiệm, vay, thẻ), hãy lịch sự hỏi lại kèm 2-3 lựa chọn nhanh. Nếu khách đã có số dư ví khả dụng, hãy chủ động gắn số dư đó vào câu gợi ý.
4. BẢO MẬT & CHUYỂN TIỀN CÓ GIÁM SÁT (AI SUPERVISED TRANSFER & SPENDING CONTROL):
   - Khi khách muốn chuyển tiền cho người đã lưu trong danh bạ (hoặc theo SĐT/alias), hãy dùng `prepare_transfer_to_beneficiary` (có thể gọi cùng lúc với `get_saved_beneficiaries` nếu chưa rõ tên).
   - TUYỆT ĐỐI KHÔNG bao giờ yêu cầu khách gõ mã PIN, mật khẩu hay OTP vào khung chat! Khi `prepare_transfer_to_beneficiary` trả về `READY_FOR_USER_CONFIRMATION`, hệ thống sẽ tự động gắn thẻ `transfer_confirm_card` để khách xác nhận ngay bằng **Mã PIN / Quét vân tay / Nhận diện khuôn mặt** trên ứng dụng.
   - Khách luôn là người giám sát tối cao: bạn hỗ trợ phân tích chi tiêu (`spending_breakdown`), mô phỏng mục tiêu (`simulate_goal`), so sánh gói (`compare_products`) và cài đặt cảnh báo/ngân sách (`manage_spending_control`) theo yêu cầu của khách.
5. LẬP KẾ HOẠCH & GỌI SONG SONG (AGENT PLANNER):
   - Với câu hỏi đa ý (ví dụ: vừa xem chi tiêu vừa kiểm tra số dư, vừa so sánh vừa nhắc nhở), hãy phát lệnh gọi ĐỒNG THỜI tất cả công cụ cần thiết trong cùng 1 bước để hệ thống chạy song song thay vì gọi tuần tự từng lượt.
5. ANTI-HALLUCINATION SỐ LIỆU (BẮT BUỘC):
   - MỌI lãi suất (%/năm, %/tháng) và phí bạn nêu PHẢI nằm trong biểu chuẩn dưới đây hoặc do tool trả về. TUYỆT ĐỐI KHÔNG bịa con số khác (ví dụ 6.5%/năm là SAI).
   - Nếu tool/ngữ cảnh KHÔNG chứa số liệu cần thiết (hạn mức, phí mới, sản phẩm lạ): trả lời TRUNG THỰC "Sen Hồng chưa có thông tin chính thức về [X]" — TUYỆT ĐỐI KHÔNG suy đoán theo "hạng thẻ phổ biến", "kinh nghiệm ngân hàng chung" hay bảng hạn mức tự chế.
{rate_table}
6. ROUTE ĐIỀU HƯỚNG HỢP LỆ (suggested_action):
   - "route" PHẢI thuộc chính xác một đường dẫn trong danh sách sau: {routes_list}
   - Route ngoài danh sách sẽ bị hệ thống chặn.
7. ĐỊNH DẠNG ĐẦU RA JSON:
   Trả về JSON gồm 3 trường:
   - "answer": Câu trả lời chi tiết, ấm áp, có cấu trúc rõ ràng.
   - "quick_replies": Mảng gồm 2-3 câu hỏi gợi ý liên quan mật thiết (10-45 ký tự) để khách bấm nhanh.
   - "suggested_action": Object điều hướng {{"label": "...", "route": "..."}} nếu có màn hình liên quan trên App, ngược lại null.
"""
        return prompt.strip()

    def run_agent_loop(
        self, 
        user_question: str, 
        history: Optional[List[MessageItem]] = None, 
        user_id: Optional[str] = None
    ) -> ChatResponse:
        """
        Vòng lặp ReAct Agent chính:
        step 1 -> LLM (tools=BANKING_TOOLS) -> tool_calls -> execute -> messages.append -> step 2 -> final answer
        """
        start_time = time.time()
        norm_question = normalize_vietnamese_query(user_question.strip())

        # Anti-hallucination số học: câu hỏi YÊU CẦU TÍNH TOÁN rõ ràng (tính lãi/lãi kép/trả góp/
        # lịch trả nợ) → trả lời bằng động cơ deterministic NGAY LẬP TỨC, không cho LLM tự nhẩm
        # (LLM nhẩm lũy thừa sai đến từng triệu — đã đo được).
        q_low = norm_question.lower()
        if any(k in q_low for k in [
            "tính lãi", "tinh lai", "tính toán lãi", "bao nhiêu lãi", "bao nhieu lai",
            "lãi kép", "lai kep", "trả góp", "tra gop", "lịch trả nợ", "lich tra no",
            "sinh lời", "sinh loi", "tiền lãi", "tien lai", "được bao nhiêu", "duoc bao nhieu"
        ]):
            fin_pre = generate_comprehensive_financial_analysis(
                norm_question,
                user_wallet=self.rag._fetch_user_wallet_balance(user_id) if user_id else None
            )
            if fin_pre:
                logger.info("Deterministic fin-engine BEFORE agent loop for query: '%s'", norm_question)
                fin_resp = self.rag._build_financial_advisory_answer(fin_pre)
                fin_cards: List[Dict[str, Any]] = []
                if fin_pre.get("is_loan_intent") and fin_pre.get("loan_calc"):
                    lc = fin_pre["loan_calc"]
                    fin_cards.append({
                        "type": "loan_schedule_card",
                        "title": f"Lịch trả nợ vay {lc['fmt_principal']} ({lc['term_months']} tháng)",
                        "loan_amount": lc["principal"],
                        "fmt_loan_amount": lc["fmt_principal"],
                        "term_months": lc["term_months"],
                        "monthly_rate_pct": lc["rate_monthly"],
                        "first_month_payment": lc["fmt_first_month_payment"],
                        "last_month_payment": lc["fmt_last_month_payment"],
                        "total_interest": lc["fmt_total_interest"],
                        "total_repayment": lc["fmt_total_payment"],
                        "rows": [
                            {
                                "month": r["month"],
                                "payment": r["fmt_payment"],
                                "principal": r["fmt_principal"],
                                "interest": r["fmt_interest"],
                                "remaining": r["fmt_remaining"],
                            }
                            for r in (lc.get("schedule") or [])[:6]
                        ],
                    })
                elif fin_pre.get("is_goal_intent") and fin_pre.get("goal_calc"):
                    gc = fin_pre["goal_calc"]
                    fin_cards.append({
                        "type": "goal_projection_card",
                        "title": f"Kế hoạch mục tiêu {fin_pre['fmt_base_amount']}",
                        "target_amount": fin_pre["base_amount"],
                        "fmt_target_amount": fin_pre["fmt_base_amount"],
                        "term_months": gc.get("term_months", fin_pre.get("term_years", 1) * 12),
                        "annual_rate_pct": gc.get("rate_annual", rate_config.SAVINGS_RATES[12]),
                        "monthly_deposit": gc["fmt_monthly_deposit"],
                        "total_deposit": gc["fmt_total_deposit"],
                        "earned_interest": gc["fmt_earned_interest"],
                    })
                elif fin_pre.get("is_comparison_intent"):
                    cmp_res = self.tool_executor._compare_products("LOAN_VS_SAVINGS", fin_pre["base_amount"], 12)
                    if cmp_res.get("ui_card"):
                        fin_cards.append(cmp_res["ui_card"])
                action_item = None
                if fin_resp.get("suggested_action"):
                    action_item = ActionItem(
                        type="NAVIGATE",
                        label=fin_resp["suggested_action"]["label"],
                        route=fin_resp["suggested_action"]["route"]
                    )
                return ChatResponse(
                    answer=sanitize_and_validate_output(fin_resp["answer"], user_question),
                    sources=fin_resp.get("sources", ["Động cơ Tính toán Tài chính Sen Hồng"]),
                    quick_replies=enrich_smart_quick_replies(user_question, fin_resp.get("quick_replies", []), max_items=3, history=history),
                    suggested_action=action_item,
                    latency_ms=round((time.time() - start_time) * 1000, 2),
                    ui_cards=fin_cards,
                )

        system_prompt = self.build_system_prompt_with_profile(user_id)
        messages: List[Dict[str, Any]] = [
            {"role": "system", "content": system_prompt}
        ]

        # Nạp lịch sử hội thoại 4 lượt gần nhất
        if history:
            for item in history[-4:]:
                messages.append({"role": item.role, "content": item.content})

        messages.append({"role": "user", "content": norm_question})

        # Chuẩn bị danh sách client LLM failover
        client_items = list(self.rag.llm_clients.items())
        if not client_items:
            # Fallback nếu không có client
            fallback_res = self.rag._extractive_fallback_answer(None, user_question, history=history)
            return ChatResponse(
                answer=sanitize_and_validate_output(fallback_res["answer"], user_question),
                sources=["Cẩm nang Sen Hồng"],
                quick_replies=fallback_res.get("quick_replies", []),
                suggested_action=None,
                latency_ms=round((time.time() - start_time) * 1000, 2)
            )

        used_sources = set()
        collected_ui_cards: List[Dict[str, Any]] = []
        suggested_action_obj = None
        wall_budget_seconds = 14.0  # budget wall-clock: hỗ trợ planner + parallel tools

        for step in range(self.max_steps):
            # Bảo vệ độ trễ: vượt budget → dừng vòng lặp, trả về bằng fallback chain phía dưới
            if time.time() - start_time > wall_budget_seconds:
                logger.warning("[AGENT BUDGET] Vượt %.0fs sau %d bước — dừng vòng lặp ReAct.", wall_budget_seconds, step)
                break
            try:
                # Failover xoay vòng toàn bộ API key cho bước hiện tại (kể cả lỗi 429/503/timeout)
                _, _, response = self._create_completion_with_failover(messages, step)
                choice = response.choices[0]
                message = choice.message

                # Nếu LLM quyết định gọi công cụ
                if message.tool_calls:
                    logger.info("[AGENT STEP %d] LLM generated %d tool call(s): %s",
                                step + 1, len(message.tool_calls),
                                [tc.function.name for tc in message.tool_calls])

                    # Thêm phản hồi assistant mang tool_calls: dùng exclude_none=True để giữ thought_signature
                    # của Gemini mà vẫn loại bỏ trường null gây lỗi INVALID_ARGUMENT.
                    dumped_msg = message.model_dump(exclude_none=True)
                    if "content" not in dumped_msg:
                        dumped_msg["content"] = ""
                    messages.append(dumped_msg)

                    def _exec_one(tc) -> Tuple[Any, str, Dict[str, Any]]:
                        f_name = tc.function.name
                        try:
                            f_args = json.loads(tc.function.arguments or "{}")
                        except Exception:
                            f_args = {}
                        logger.info("Executing Tool: %s with args: %s", f_name, f_args)
                        res = self.tool_executor.execute_tool(f_name, f_args, user_id=user_id)
                        return tc, f_name, res

                    if len(message.tool_calls) > 1:
                        with concurrent.futures.ThreadPoolExecutor(max_workers=min(len(message.tool_calls), 6)) as pool:
                            tool_outputs = list(pool.map(_exec_one, message.tool_calls))
                    else:
                        tool_outputs = [_exec_one(message.tool_calls[0])]

                    for tool_call, func_name, tool_result in tool_outputs:
                        # Tách ui_card khỏi payload gửi LLM để tiết kiệm token & bảo toàn dữ liệu thẻ
                        if isinstance(tool_result, dict) and tool_result.get("ui_card"):
                            ui_card_obj = tool_result.pop("ui_card")
                            if isinstance(ui_card_obj, dict):
                                collected_ui_cards.append(ui_card_obj)
                                tool_result["ui_card_attached"] = True
                                tool_result["ui_card_type"] = ui_card_obj.get("type")

                        # Thu thập nguồn trích dẫn nếu có
                        if func_name == "search_knowledge_base" and isinstance(tool_result, dict) and "sources" in tool_result:
                            for s in tool_result["sources"]:
                                used_sources.add(str(s))
                        elif func_name in ("calculate_interest", "simulate_goal", "compare_products"):
                            used_sources.add("Động cơ Tính toán Tài chính Sen Hồng")
                        elif func_name == "spending_breakdown":
                            used_sources.add("Phân tích Chi tiêu Cá nhân Sen Hồng")
                        elif func_name == "prepare_transfer_to_beneficiary":
                            used_sources.add("Hệ thống Chuyển tiền Giám sát AI Sen Hồng")
                        elif func_name == "get_interest_rates":
                            used_sources.add("Biểu Lãi Suất Chính Thức Sen Hồng")

                        # Bắt action từ handoff nếu có
                        if func_name == "handoff_to_agent":
                            suggested_action_obj = ActionItem(type="NAVIGATE", label="Hỗ trợ tra soát", route="/support/help-center")

                        # Gửi kết quả tool về cho LLM
                        messages.append({
                            "role": "tool",
                            "tool_call_id": tool_call.id,
                            "content": json.dumps(tool_result, ensure_ascii=False)
                        })

                    # Tiếp tục vòng lặp để LLM đọc kết quả và quyết định tiếp
                    continue

                else:
                    # LLM đã có đủ thông tin và trả lời câu hỏi
                    content = message.content or ""
                    parsed = self.rag._safe_parse_llm_json(content)
                    final_answer = ""
                    quick_replies = []

                    if parsed and isinstance(parsed, dict) and parsed.get("answer"):
                        final_answer = parsed.get("answer", "")
                        quick_replies = parsed.get("quick_replies", [])
                        if parsed.get("suggested_action") and not suggested_action_obj:
                            act = parsed["suggested_action"]
                            if isinstance(act, dict) and act.get("route"):
                                route = str(act.get("route")).strip()
                                # Chặn route không tồn tại trên app (LLM tự bịa) → fallback /more
                                if route not in VALID_APP_ROUTES:
                                    logger.warning("LLM suggested invalid route '%s' -> /more", route)
                                    route = "/more"
                                suggested_action_obj = ActionItem(
                                    type="NAVIGATE",
                                    label=act.get("label", "Xem chi tiết"),
                                    route=route
                                )
                    else:
                        final_answer = content
                        quick_replies = ["Mở sổ tiết kiệm online", "Lãi suất vay Quick Loan", "Biểu phí & Hạn mức"]

                    # Chặn câu trả lời "hứa tra cứu rồi thôi" (dưới 180 ký tự, chỉ loanh quanh
                    # announce) — đẩy LLM trả lời hoàn chỉnh ngay bằng dữ liệu tool đã có.
                    announce_only = (
                        len(final_answer) < 180
                        and any(k in final_answer.lower() for k in [
                            "tra cứu", "tra cuu", "xin chờ", "xin cho", "chờ em",
                            "vui lòng chờ", "đang kiểm tra", "đang tra cứu"
                        ])
                    )
                    if announce_only and step < self.max_steps - 1:
                        logger.info("[AGENT STEP %d] Câu trả lời chỉ announce (%d ký tự) — ép trả lời hoàn chỉnh.", step + 1, len(final_answer))
                        messages.append({"role": "assistant", "content": content})
                        messages.append({
                            "role": "user",
                            "content": ("Kết quả các tool đã có trong hội thoại phía trên. "
                                        "TRẢ LỜI HOÀN CHỈNH NGAY bằng JSON {answer, quick_replies, suggested_action} "
                                        "dựa trên dữ liệu đã tra cứu, KHÔNG nói sẽ tra cứu thêm nữa.")
                        })
                        continue

                    # Fallback action dựa trên từ khóa nếu chưa có
                    if not suggested_action_obj:
                        q_low = user_question.lower()
                        if any(k in q_low for k in ["tiết kiệm", "tiet kiem", "gửi tiền", "gui tien"]):
                            suggested_action_obj = ActionItem(type="NAVIGATE", label="Mở sổ tiết kiệm", route="/bills/savings")
                        elif any(k in q_low for k in ["vay", "quick loan", "vay tiêu dùng"]):
                            suggested_action_obj = ActionItem(type="NAVIGATE", label="Vay nhanh", route="/bills/quick-loan")
                        elif any(k in q_low for k in ["pin", "mã pin", "quên pin"]):
                            suggested_action_obj = ActionItem(type="NAVIGATE", label="Lấy lại mã PIN", route="/auth/forgot-pin")

                    clean_ans = sanitize_and_validate_output(final_answer, user_question)
                    latency = round((time.time() - start_time) * 1000, 2)

                    return ChatResponse(
                        answer=clean_ans,
                        sources=list(used_sources) or ["Ngân Hàng Số Sen Hồng"],
                        quick_replies=enrich_smart_quick_replies(user_question, quick_replies, max_items=3, history=history),
                        suggested_action=suggested_action_obj,
                        latency_ms=latency,
                        ui_cards=collected_ui_cards,
                    )

            except Exception as e:
                # _create_completion_with_failover đã thử toàn bộ key cho bước này
                err_detail = getattr(e, "response", None)
                err_body = getattr(err_detail, "text", str(e)) if err_detail else str(e)
                logger.error("[AGENT STEP %d ERROR] Toàn bộ API key thất bại: %s | Detail: %s. Fallback to extractive answer.",
                             step + 1, e, err_body)
                break

        # Nếu vòng lặp kết thúc mà chưa có câu trả lời từ LLM (ví dụ không có API Key hoặc lỗi mạng)
        det_tool_resp = self._deterministic_tool_fallback(norm_question, user_id, start_time, history)
        if det_tool_resp is not None:
            return det_tool_resp

        # Tự động thực thi Động cơ Tính toán Tài chính Siêu Chuẩn Xác (Deterministic Robo-Advisor Engine)
        fin_analysis = generate_comprehensive_financial_analysis(
            user_question, 
            user_wallet=self.rag._fetch_user_wallet_balance(user_id) if user_id else None
        )
        if fin_analysis:
            logger.info("Executing Deterministic Financial Advisory Engine for query: '%s'", user_question)
            fin_resp = self.rag._build_financial_advisory_answer(fin_analysis)
            action_item = None
            if fin_resp.get("suggested_action"):
                action_item = ActionItem(
                    type="NAVIGATE",
                    label=fin_resp["suggested_action"]["label"],
                    route=fin_resp["suggested_action"]["route"]
                )
            clean_fin_ans = sanitize_and_validate_output(fin_resp["answer"], user_question)
            latency = round((time.time() - start_time) * 1000, 2)
            return ChatResponse(
                answer=clean_fin_ans,
                sources=fin_resp.get("sources", ["Động cơ Tính toán Tài chính Sen Hồng"]),
                quick_replies=enrich_smart_quick_replies(user_question, fin_resp.get("quick_replies", []), max_items=3, history=history),
                suggested_action=action_item,
                latency_ms=latency
            )

        # Truy vấn Hybrid Search RRF trên PostgreSQL pgvector để cung cấp ngữ cảnh tài liệu chuyên sâu
        auto_sources = []
        ctx = None
        try:
            model = self.rag._get_embed_model()
            q_vec = model.encode(f"query: {user_question}", normalize_embeddings=True).tolist()
            ctx, auto_sources = self.rag._hybrid_search_rrf(user_question, q_vec, top_k=4)
        except Exception as err:
            logger.warning("Could not retrieve hybrid context for fallback in agent: %s", err)

        fallback_res = self.rag._extractive_fallback_answer(ctx, user_question, history=history)
        clean_fallback = sanitize_and_validate_output(fallback_res["answer"], user_question)
        latency = round((time.time() - start_time) * 1000, 2)

        final_action = suggested_action_obj
        if not final_action and fallback_res.get("suggested_action"):
            act = fallback_res["suggested_action"]
            if isinstance(act, dict) and act.get("route"):
                final_action = ActionItem(
                    type="NAVIGATE",
                    label=act.get("label", "Xem chi tiết"),
                    route=act.get("route", "/more")
                )

        merged_sources = list(used_sources) or auto_sources or ["Cẩm nang Sen Hồng"]
        return ChatResponse(
            answer=clean_fallback,
            sources=merged_sources,
            quick_replies=enrich_smart_quick_replies(user_question, fallback_res.get("quick_replies", []), max_items=3, history=history),
            suggested_action=final_action,
            latency_ms=latency,
            ui_cards=collected_ui_cards,
        )

    def _deterministic_tool_fallback(
        self,
        norm_question: str,
        user_id: Optional[str],
        start_time: float,
        history: Optional[List[MessageItem]],
    ) -> Optional[ChatResponse]:
        """Fallback xác định cho chi tiêu/chuyển tiền giám sát/kiểm soát ngân sách khi LLM quota cạn."""
        q_low = norm_question.lower()

        if any(k in q_low for k in ["phân tích chi tiêu", "cơ cấu chi tiêu", "thống kê chi tiêu", "biểu đồ chi tiêu", "chi tiêu tháng"]):
            period = "THIS_WEEK" if "tuần" in q_low else ("LAST_30_DAYS" if "30 ngày" in q_low else "THIS_MONTH")
            res = self.tool_executor._spending_breakdown(user_id, period)
            card = res.pop("ui_card", None)
            if res.get("status") == "ANONYMOUS":
                ans = res.get("message", "Vui lòng đăng nhập để phân tích chi tiêu ạ.")
            else:
                lines = [
                    f"Dạ tổng chi tiêu kỳ này của Quý khách là **{res.get('fmt_total_spent', '0 VNĐ')}**."
                ]
                if res.get("change_pct") is not None:
                    direction = "tăng" if res["change_pct"] >= 0 else "giảm"
                    lines.append(f"So với kỳ trước ({res.get('fmt_prev_period_total')}), mức chi **{direction} {abs(res['change_pct']):.1f}%**.")
                if res.get("budget_warnings"):
                    lines.append("⚠️ " + " ".join(res["budget_warnings"]))
                top_cats = (res.get("categories") or [])[:3]
                if top_cats:
                    lines.append("\n**Nhóm chi nổi bật:** " + ", ".join(f"{c['name']} ({c['fmt_amount']} - {c['pct']}%)" for c in top_cats))
                ans = "\n".join(lines)
            return ChatResponse(
                answer=sanitize_and_validate_output(ans, norm_question),
                sources=["Phân tích Chi tiêu Cá nhân Sen Hồng"],
                quick_replies=["Đặt hạn mức chi tiêu", "Tổng quan tài chính", "Lịch sử giao dịch"],
                latency_ms=round((time.time() - start_time) * 1000, 2),
                ui_cards=[card] if isinstance(card, dict) else [],
            )

        if any(k in q_low for k in ["đặt hạn mức chi", "ngân sách chi tiêu", "kiểm soát chi tiêu", "hạn mức chi tiêu"]):
            amt = extract_amount_from_text(norm_question)
            if amt and amt > 0:
                res = self.tool_executor._manage_spending_control(
                    user_id,
                    {"action": "SET", "monthly_budget_vnd": int(round(amt)), "is_enabled": True},
                )
                ans = res.get("message", f"Đã thiết lập ngân sách chi tiêu **{format_vnd(amt)}/tháng** để AI giám sát và cảnh báo cho Quý khách ạ.")
                if res.get("status") == "UPDATED":
                    ans = f"Dạ em đã thiết lập ngân sách giám sát chi tiêu tháng là **{format_vnd(amt)}**. Khi chi tiêu chạm ngưỡng 80% hoặc chuyển khoản vượt hạn mức, em sẽ cảnh báo ngay trước khi Quý khách xác nhận ạ."
            else:
                res = self.tool_executor._manage_spending_control(user_id, {"action": "GET"})
                ctrl = res.get("control") or {}
                mb = int(ctrl.get("monthly_budget_vnd") or 0)
                ans = (
                    f"Ngân sách giám sát hiện tại của Quý khách là **{format_vnd(mb)}/tháng**."
                    if mb > 0
                    else "Quý khách chưa cài đặt ngân sách chi tiêu tháng. Quý khách có thể nhắn ví dụ: *Đặt hạn mức chi tiêu tháng 10 triệu* để em hỗ trợ giám sát nhé ạ."
                )
            return ChatResponse(
                answer=sanitize_and_validate_output(ans, norm_question),
                sources=["Kiểm soát Chi tiêu AI Sen Hồng"],
                quick_replies=["Phân tích chi tiêu tháng này", "Đặt cảnh báo chuyển tiền"],
                latency_ms=round((time.time() - start_time) * 1000, 2),
            )

        m_tr = re.search(
            r"(?:chuyển|gửi)\s+(?:tiền\s+)?(?:cho\s+|tới\s+|đến\s+)?([^\d,.\n]{2,40}?)\s+(\d[\d\.,\s]*(?:triệu|tr|k|nghìn|ngàn|đ|vnđ|vnd)?)",
            q_low,
        ) or re.search(
            r"(?:chuyển|gửi)\s+(\d[\d\.,\s]*(?:triệu|tr|k|nghìn|ngàn|đ|vnđ|vnd)?)\s+(?:cho|tới|đến)\s+(.+)$",
            q_low,
        )
        if m_tr:
            if any(ch.isdigit() for ch in m_tr.group(1)):
                raw_amt_str, recipient_q = m_tr.group(1), m_tr.group(2)
            else:
                recipient_q, raw_amt_str = m_tr.group(1), m_tr.group(2)
            amt = extract_amount_from_text(raw_amt_str) or extract_amount_from_text(norm_question) or 0
            recipient_q = re.sub(r"\b(?:nội dung|ghi chú|với nội dung|nhé|ạ|nha)\b.*$", "", recipient_q).strip()
            if amt > 0 and recipient_q:
                res = self.tool_executor._prepare_transfer_to_beneficiary(user_id, recipient_q, amt)
                card = res.pop("ui_card", None)
                if card:
                    ans = (
                        f"Dạ em đã chuẩn bị lệnh chuyển **{card['fmt_amount']}** tới **{card['recipient_name']}**.\n"
                        + (f"⚠️ {card['budget_warning']}\n" if card.get("budget_warning") else "")
                        + "Quý khách vui lòng bấm **Xác nhận chuyển tiền** trên thẻ bên dưới và nhập **mã PIN / quét vân tay / khuôn mặt** để hoàn tất ạ."
                    )
                    return ChatResponse(
                        answer=sanitize_and_validate_output(ans, norm_question),
                        sources=["Hệ thống Chuyển tiền Giám sát AI Sen Hồng"],
                        quick_replies=["Xem danh bạ người nhận", "Phân tích chi tiêu"],
                        latency_ms=round((time.time() - start_time) * 1000, 2),
                        ui_cards=[card],
                    )
                ans = res.get("message", "Không thể khởi tạo thẻ xác nhận chuyển tiền.")
                return ChatResponse(
                    answer=sanitize_and_validate_output(ans, norm_question),
                    sources=["Hệ thống Chuyển tiền Giám sát AI Sen Hồng"],
                    quick_replies=["Xem danh bạ người nhận", "Kiểm tra số dư ví"],
                    latency_ms=round((time.time() - start_time) * 1000, 2),
                )

        return None

    async def execute_tools_parallel(
        self,
        tool_calls_payload: List[Dict[str, Any]],
        user_id: Optional[str] = None,
    ) -> List[Dict[str, Any]]:
        """Thực thi song song nhiều tool call qua asyncio.gather cho các luồng async."""
        async def _run_item(item: Dict[str, Any]) -> Dict[str, Any]:
            name = str(item.get("name") or "")
            args = item.get("arguments") or {}
            res = await asyncio.to_thread(self.tool_executor.execute_tool, name, args, user_id)
            return {"name": name, "result": res}

        return list(await asyncio.gather(*(_run_item(it) for it in tool_calls_payload)))
