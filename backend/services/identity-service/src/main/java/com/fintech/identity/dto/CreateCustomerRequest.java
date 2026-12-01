package com.fintech.identity.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.*;

import java.time.LocalDate;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CreateCustomerRequest {

    @NotBlank(message = "Số điện thoại là bắt buộc")
    @Pattern(regexp = "^(0|\\+84)[3|5|7|8|9][0-9]{8}$", message = "Số điện thoại Việt Nam không hợp lệ")
    private String phoneNumber;

    @NotBlank(message = "Họ và tên là bắt buộc")
    @Size(max = 100, message = "Họ và tên không vượt quá 100 ký tự")
    private String fullName;

    @NotBlank(message = "Email là bắt buộc")
    @Email(message = "Định dạng email không hợp lệ")
    private String email;

    @Size(min = 6, max = 64, message = "Mật khẩu phải từ 6 đến 64 ký tự")
    private String password;

    @Size(max = 20, message = "Số CCCD/CMND không vượt quá 20 ký tự")
    private String identityCardNumber;

    private LocalDate dateOfBirth;

    @Size(max = 20, message = "Giới tính không vượt quá 20 ký tự")
    private String gender;

    @Size(max = 255, message = "Địa chỉ không vượt quá 255 ký tự")
    private String address;

    private LocalDate identityCardIssuedDate;

    @Size(max = 100, message = "Nơi cấp không vượt quá 100 ký tự")
    private String identityCardIssuedPlace;

    @Size(max = 36, message = "Mã chi nhánh không vượt quá 36 ký tự")
    private String branchId;

    @Size(max = 32, message = "Cấp độ KYC không vượt quá 32 ký tự")
    private String kycTier;
}
