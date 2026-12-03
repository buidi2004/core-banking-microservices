package com.fintech.ekyc.nfc;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.port.PassiveAuthenticationPort;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import net.sf.scuba.tlv.TLVInputStream;
import org.bouncycastle.cert.X509CertificateHolder;
import org.bouncycastle.cert.jcajce.JcaX509CertificateConverter;
import org.bouncycastle.cms.CMSSignedData;
import org.bouncycastle.cms.SignerInformation;
import org.bouncycastle.cms.SignerInformationVerifier;
import org.bouncycastle.cms.jcajce.JcaSimpleSignerInfoVerifierBuilder;
import org.bouncycastle.util.Store;
import org.jmrtd.lds.SODFile;
import org.jmrtd.lds.icao.DG2File;
import org.jmrtd.lds.iso19794.FaceImageInfo;
import org.jmrtd.lds.iso19794.FaceInfo;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Service;

import javax.imageio.ImageIO;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.security.MessageDigest;
import java.security.cert.CertPathBuilder;
import java.security.cert.CertStore;
import java.security.cert.CollectionCertStoreParameters;
import java.security.cert.PKIXBuilderParameters;
import java.security.cert.PKIXCertPathBuilderResult;
import java.security.cert.TrustAnchor;
import java.security.cert.X509CertSelector;
import java.security.cert.X509Certificate;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Collection;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Triển khai chuẩn ICAO 9303 Passive Authentication (PA) cho CCCD gắn chip:
 *  1. Giải mã EF.SOD (tag 0x77) thành CMS SignedData + LDSSecurityObject
 *  2. Verify chữ ký CMS của Document Signer Certificate (DSC) bằng BouncyCastle
 *  3. Verify chuỗi PKIX từ CSCA Trust Store → DSC
 *  4. Đối chiếu SHA-256/SHA-512 từng EF.DGx raw BER-TLV với map hash trong EF.SOD
 *  5. Đối chiếu chipPhoto khách hàng gửi lên phải khớp ảnh trích từ EF.DG2
 */
@Slf4j
@Service
@Primary
@RequiredArgsConstructor
public class PassiveAuthenticationService implements PassiveAuthenticationPort {

    private static final int EF_SOD_TAG = 0x77;
    private static final double MAX_REENCODED_IMAGE_MAD = 8.0;

    private final EkycProperties properties;
    private final CscaTrustStoreProvider cscaTrustStoreProvider;
    private final NfcPassiveAuthRecordRepository recordRepository;

    @Override
    public PassiveAuthResult verify(
            Map<String, Object> paEvidence,
            Map<String, Object> nfcData,
            byte[] chipBytes) {
        CscaTrustStoreProvider.ensureBouncyCastleProvider();

        if (!properties.getNfc().getCsca().isEnabled()) {
            return PassiveAuthResult.skipped("Passive authentication disabled");
        }

        if (paEvidence == null || paEvidence.isEmpty()) {
            if (properties.getNfc().getCsca().isStrictMode()) {
                return failAndPersist(
                        Status.INVALID_EVIDENCE,
                        "EKYC_NFC_PA_EVIDENCE_MISSING",
                        "Thiếu chứng cứ Passive Authentication (EF.SOD / EF.DGx) từ chip NFC.",
                        null, null, null, null, null, null, false, Map.of("strictMode", true));
            }
            return PassiveAuthResult.skipped("No paEvidence supplied (non-strict transition mode)");
        }

        byte[] sodBytes = decodeBase64Field(paEvidence.get("sodBytes"));
        if (sodBytes == null || sodBytes.length == 0) {
            return failAndPersist(
                    Status.INVALID_EVIDENCE,
                    "EKYC_NFC_SOD_MISSING",
                    "Thiếu dữ liệu chữ ký số EF.SOD trong paEvidence.",
                    null, null, null, null, null, null, false, Map.of());
        }

        Map<Integer, byte[]> rawDataGroups = decodeDataGroups(paEvidence.get("dataGroups"));
        if (!rawDataGroups.containsKey(1) || !rawDataGroups.containsKey(2)) {
            return failAndPersist(
                    Status.INVALID_EVIDENCE,
                    "EKYC_NFC_DG_REQUIRED_MISSING",
                    "paEvidence phải bao gồm đầy đủ EF.DG1 và EF.DG2.",
                    null, null, null, sha256Hex(sodBytes), null, null, false, Map.of());
        }

        String sodSha256 = sha256Hex(sodBytes);

        // 1. Parse EF.SOD (JMRTD SODFile + unwrap tag 0x77 thành CMS SignedData)
        SODFile sodFile;
        CMSSignedData cmsSignedData;
        try {
            sodFile = new SODFile(new ByteArrayInputStream(sodBytes));
            byte[] cmsDer = unwrapSodContentInfo(sodBytes);
            cmsSignedData = new CMSSignedData(cmsDer);
        } catch (Exception e) {
            return failAndPersist(
                    Status.INVALID_EVIDENCE,
                    "EKYC_NFC_SOD_PARSE_ERROR",
                    "Không thể giải mã cấu trúc CMS/LDS của EF.SOD: " + e.getMessage(),
                    null, null, null, sodSha256, null, null, false, Map.of("cause", e.getMessage()));
        }

        // 2. Lấy DSC & verify CMS signature
        Collection<SignerInformation> signers = cmsSignedData.getSignerInfos().getSigners();
        if (signers == null || signers.isEmpty()) {
            return failAndPersist(
                    Status.TAMPERED,
                    "EKYC_NFC_SOD_NO_SIGNER",
                    "EF.SOD không chứa SignerInformation hợp lệ.",
                    null, null, null, sodSha256, sodFile.getDigestAlgorithm(), null, false, Map.of());
        }

        SignerInformation primarySigner = signers.iterator().next();
        X509Certificate dscCert;
        List<X509Certificate> cmsCerts;
        try {
            cmsCerts = extractCmsCertificates(cmsSignedData, sodFile);
            dscCert = resolveSignerCertificate(cmsSignedData, primarySigner, sodFile, cmsCerts);
        } catch (Exception e) {
            return failAndPersist(
                    Status.TAMPERED,
                    "EKYC_NFC_DSC_INVALID",
                    "Không trích xuất được chứng thư số Document Signer (DSC): " + e.getMessage(),
                    null, null, null, sodSha256, sodFile.getDigestAlgorithm(), null, false, Map.of());
        }

        if (dscCert == null) {
            return failAndPersist(
                    Status.TAMPERED,
                    "EKYC_NFC_DSC_MISSING",
                    "Không tìm thấy Document Signer Certificate (DSC) trong EF.SOD.",
                    null, null, null, sodSha256, sodFile.getDigestAlgorithm(), null, false, Map.of());
        }

        String dscSubject = dscCert.getSubjectX500Principal().getName();
        String dscSerial = dscCert.getSerialNumber().toString(16);
        String dscFingerprint = computeCertSha256(dscCert);
        String digestAlgorithm = normalizeDigestAlgorithm(sodFile.getDigestAlgorithm());

        try {
            SignerInformationVerifier verifier = new JcaSimpleSignerInfoVerifierBuilder()
                    .setProvider("BC")
                    .build(dscCert);
            if (!primarySigner.verify(verifier)) {
                return failAndPersist(
                        Status.TAMPERED,
                        "EKYC_NFC_SOD_SIGNATURE_INVALID",
                        "Chữ ký số CMS trên EF.SOD không khớp với DSC (dữ liệu có dấu hiệu bị sửa đổi).",
                        dscSubject, null, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false, Map.of());
            }
        } catch (Exception e) {
            return failAndPersist(
                    Status.TAMPERED,
                    "EKYC_NFC_SOD_SIGNATURE_INVALID",
                    "Xác thực chữ ký CMS trên EF.SOD thất bại: " + e.getMessage(),
                    dscSubject, null, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false, Map.of());
        }

        // 3. Verify PKIX Trust Chain CSCA -> DSC
        //    Ở chế độ non-strict (dev/sandbox khi chưa nạp cert CSCA), vẫn bắt buộc kiểm tra
        //    chữ ký CMS EF.SOD, hash toàn bộ EF.DGx và đối chiếu ảnh DG2 ↔ chipPhoto ở bước 4-5;
        //    chỉ tạm bỏ qua kiểm chứng chuỗi tin cậy CSCA nếu trust store đang rỗng.
        Set<TrustAnchor> trustAnchors = cscaTrustStoreProvider.getTrustAnchors();
        boolean cscaVerified = false;
        String cscaSubject = null;
        if (trustAnchors.isEmpty()) {
            if (properties.getNfc().getCsca().isStrictMode()) {
                return failAndPersist(
                        Status.UNTRUSTED_CSCA,
                        "EKYC_NFC_UNTRUSTED_CSCA",
                        "Kho chứng thư gốc CSCA chưa có chứng thư tin cậy nào để xác thực DSC.",
                        dscSubject, null, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false, Map.of());
            }
        } else {
            try {
                X509CertSelector selector = new X509CertSelector();
                selector.setCertificate(dscCert);

                PKIXBuilderParameters pkixParams = new PKIXBuilderParameters(trustAnchors, selector);
                pkixParams.setRevocationEnabled(properties.getNfc().getCsca().isCheckRevocation());

                List<X509Certificate> storePool = new ArrayList<>(cmsCerts);
                storePool.addAll(cscaTrustStoreProvider.getCertificates());
                CertStore intermediateStore = CertStore.getInstance(
                        "Collection",
                        new CollectionCertStoreParameters(storePool),
                        "BC");
                pkixParams.addCertStore(intermediateStore);

                CertPathBuilder builder = CertPathBuilder.getInstance("PKIX", "BC");
                PKIXCertPathBuilderResult pkixResult = (PKIXCertPathBuilderResult) builder.build(pkixParams);
                X509Certificate rootCert = pkixResult.getTrustAnchor().getTrustedCert();
                cscaSubject = rootCert != null
                        ? rootCert.getSubjectX500Principal().getName()
                        : pkixResult.getTrustAnchor().getCAName();
                cscaVerified = true;
            } catch (Exception e) {
                return failAndPersist(
                        Status.UNTRUSTED_CSCA,
                        "EKYC_NFC_UNTRUSTED_CSCA",
                        "Chứng thư DSC không thuộc chuỗi tin cậy CSCA hợp lệ: " + e.getMessage(),
                        dscSubject, null, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false, Map.of());
            }
        }

        // 4. Đối chiếu hash từng EF.DGx raw BER-TLV với EF.SOD LDSSecurityObject
        Map<Integer, byte[]> sodHashes = sodFile.getDataGroupHashes();
        if (sodHashes == null || sodHashes.isEmpty()) {
            return failAndPersist(
                    Status.TAMPERED,
                    "EKYC_NFC_SOD_NO_DG_HASHES",
                    "EF.SOD không chứa bảng băm Data Group.",
                    dscSubject, cscaSubject, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false, Map.of());
        }

        MessageDigest md;
        try {
            md = MessageDigest.getInstance(digestAlgorithm, "BC");
        } catch (Exception e) {
            return failAndPersist(
                    Status.INVALID_EVIDENCE,
                    "EKYC_NFC_UNSUPPORTED_DIGEST",
                    "Thuật toán băm EF.SOD không được hỗ trợ: " + digestAlgorithm,
                    dscSubject, cscaSubject, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false, Map.of());
        }

        List<String> verifiedDgs = new ArrayList<>();
        for (Map.Entry<Integer, byte[]> entry : rawDataGroups.entrySet()) {
            int dgNum = entry.getKey();
            byte[] dgBytes = entry.getValue();
            byte[] expectedHash = sodHashes.get(dgNum);
            if (expectedHash == null || expectedHash.length == 0) {
                return failAndPersist(
                        Status.TAMPERED,
                        "EKYC_NFC_DG_HASH_MISSING",
                        "EF.SOD không chứa hash cho EF.DG" + dgNum + ".",
                        dscSubject, cscaSubject, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false,
                        Map.of("missingDg", "DG" + dgNum));
            }
            md.reset();
            byte[] actualHash = md.digest(dgBytes);
            if (!MessageDigest.isEqual(actualHash, expectedHash)) {
                return failAndPersist(
                        Status.TAMPERED,
                        "EKYC_NFC_DG_HASH_MISMATCH",
                        "Dữ liệu EF.DG" + dgNum + " không khớp với chữ ký băm trong EF.SOD (nghi vấn giả mạo).",
                        dscSubject, cscaSubject, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false,
                        Map.of("tamperedDg", "DG" + dgNum));
            }
            verifiedDgs.add("DG" + dgNum);
        }

        // 5. Kiểm tra chipPhoto khớp ảnh trích từ EF.DG2 (chống tráo ảnh sau khi đọc chip)
        boolean photoMatched = true;
        if (properties.getNfc().getCsca().isVerifyChipPhotoMatch()) {
            byte[] dg2Bytes = rawDataGroups.get(2);
            byte[] dg2ExtractedPhoto = extractDg2FaceImageBytes(dg2Bytes);
            photoMatched = matchesChipPhoto(chipBytes, dg2ExtractedPhoto);
            if (!photoMatched) {
                return failAndPersist(
                        Status.PHOTO_MISMATCH,
                        "EKYC_NFC_CHIP_PHOTO_MISMATCH",
                        "Ảnh chân dung chipPhoto không khớp với ảnh gốc đã ký trong EF.DG2.",
                        dscSubject, cscaSubject, dscSerial, dscFingerprint, sodSha256, digestAlgorithm, false,
                        Map.of("verifiedDgs", verifiedDgs));
            }
        }

        String verifiedCsv = String.join(",", verifiedDgs);
        Status finalStatus = cscaVerified ? Status.VERIFIED : Status.SKIPPED;
        String finalErrorCode = cscaVerified ? null : "CSCA_TRUST_STORE_EMPTY";
        String finalMessage = cscaVerified
                ? "Passive Authentication thành công (CSCA → DSC → EF.SOD → EF.DG2)."
                : "EF.SOD CMS, hash các EF.DGx và ảnh DG2 hợp lệ (tạm bỏ qua chuỗi CSCA ở chế độ non-strict vì chưa nạp chứng thư gốc CSCA).";
        saveRecord(
                finalStatus.name(),
                dscSubject,
                cscaSubject,
                dscSerial,
                dscFingerprint,
                sodSha256,
                digestAlgorithm,
                verifiedCsv,
                photoMatched,
                finalErrorCode,
                cscaVerified ? "OK" : finalMessage);

        Map<String, Object> diagnostics = new LinkedHashMap<>();
        diagnostics.put("status", finalStatus.name());
        diagnostics.put("cscaVerified", cscaVerified);
        diagnostics.put("sodSignatureValid", true);
        diagnostics.put("dscSubject", dscSubject);
        if (cscaSubject != null) diagnostics.put("cscaSubject", cscaSubject);
        diagnostics.put("dscFingerprintSha256", dscFingerprint);
        diagnostics.put("digestAlgorithm", digestAlgorithm);
        diagnostics.put("verifiedDataGroups", verifiedDgs);
        diagnostics.put("chipPhotoMatched", photoMatched);

        return new PassiveAuthResult(
                true,
                finalStatus,
                finalErrorCode,
                finalMessage,
                dscSubject,
                cscaSubject,
                verifiedDgs,
                diagnostics);
    }

    private PassiveAuthResult failAndPersist(
            Status status,
            String errorCode,
            String errorMessage,
            String dscSubject,
            String cscaSubject,
            String dscSerial,
            String dscFingerprint,
            String sodSha256,
            String digestAlgorithm,
            boolean photoMatched,
            Map<String, Object> extraDiagnostics) {
        saveRecord(
                status.name(),
                dscSubject,
                cscaSubject,
                dscSerial,
                dscFingerprint,
                sodSha256,
                digestAlgorithm,
                null,
                photoMatched,
                errorCode,
                errorMessage);

        Map<String, Object> diag = new LinkedHashMap<>(extraDiagnostics);
        diag.put("status", status.name());
        if (dscSubject != null) diag.put("dscSubject", dscSubject);
        if (cscaSubject != null) diag.put("cscaSubject", cscaSubject);

        return new PassiveAuthResult(
                false,
                status,
                errorCode,
                errorMessage,
                dscSubject,
                cscaSubject,
                List.of(),
                diag);
    }

    private void saveRecord(
            String status,
            String dscSubject,
            String cscaSubject,
            String dscSerial,
            String dscFingerprint,
            String sodSha256,
            String digestAlgorithm,
            String verifiedDgs,
            Boolean chipPhotoMatched,
            String errorCode,
            String errorMessage) {
        try {
            recordRepository.save(NfcPassiveAuthRecordEntity.builder()
                    .id(UUID.randomUUID().toString())
                    .paStatus(status)
                    .dscSubject(truncate(dscSubject, 512))
                    .cscaSubject(truncate(cscaSubject, 512))
                    .dscSerial(truncate(dscSerial, 128))
                    .dscFingerprintSha256(truncate(dscFingerprint, 128))
                    .sodSha256(truncate(sodSha256, 128))
                    .digestAlgorithm(truncate(digestAlgorithm, 32))
                    .verifiedDgs(truncate(verifiedDgs, 255))
                    .chipPhotoMatched(chipPhotoMatched)
                    .errorCode(truncate(errorCode, 64))
                    .errorMessage(errorMessage)
                    .build());
        } catch (Exception e) {
            log.warn("Không thể lưu audit record Passive Authentication: {}", e.getMessage());
        }
    }

    static byte[] unwrapSodContentInfo(byte[] sodBytes) throws Exception {
        try (TLVInputStream tlvIn = new TLVInputStream(new ByteArrayInputStream(sodBytes))) {
            int tag = tlvIn.readTag();
            if (tag == EF_SOD_TAG) {
                tlvIn.readLength();
                return tlvIn.readValue();
            }
        }
        return sodBytes;
    }

    @SuppressWarnings("unchecked")
    private static List<X509Certificate> extractCmsCertificates(CMSSignedData cms, SODFile sodFile) throws Exception {
        List<X509Certificate> out = new ArrayList<>();
        JcaX509CertificateConverter converter = new JcaX509CertificateConverter().setProvider("BC");
        Store<X509CertificateHolder> store = cms.getCertificates();
        if (store != null) {
            for (X509CertificateHolder holder : store.getMatches(null)) {
                out.add(converter.getCertificate(holder));
            }
        }
        if (out.isEmpty() && sodFile.getDocSigningCertificates() != null) {
            out.addAll(sodFile.getDocSigningCertificates());
        }
        return out;
    }

    @SuppressWarnings("unchecked")
    private static X509Certificate resolveSignerCertificate(
            CMSSignedData cms,
            SignerInformation signer,
            SODFile sodFile,
            List<X509Certificate> fallbackCerts) throws Exception {
        Store<X509CertificateHolder> store = cms.getCertificates();
        if (store != null) {
            Collection<X509CertificateHolder> matches = store.getMatches(signer.getSID());
            if (matches != null && !matches.isEmpty()) {
                return new JcaX509CertificateConverter()
                        .setProvider("BC")
                        .getCertificate(matches.iterator().next());
            }
        }
        if (sodFile.getDocSigningCertificate() != null) {
            return sodFile.getDocSigningCertificate();
        }
        return fallbackCerts.isEmpty() ? null : fallbackCerts.get(0);
    }

    static byte[] extractDg2FaceImageBytes(byte[] dg2Bytes) {
        if (dg2Bytes == null || dg2Bytes.length == 0) return null;
        try {
            DG2File dg2 = new DG2File(new ByteArrayInputStream(dg2Bytes));
            for (FaceInfo faceInfo : dg2.getFaceInfos()) {
                for (FaceImageInfo imgInfo : faceInfo.getFaceImageInfos()) {
                    byte[] imgBytes = imgInfo.getImageInputStream().readAllBytes();
                    if (imgBytes.length > 0) {
                        return imgBytes;
                    }
                }
            }
        } catch (Exception ignored) {
        }
        return scanEmbeddedImageFallback(dg2Bytes);
    }

    private static byte[] scanEmbeddedImageFallback(byte[] bytes) {
        for (int i = 0; i <= bytes.length - 4; i++) {
            if ((bytes[i] & 0xFF) == 0xFF && (bytes[i + 1] & 0xFF) == 0xD8 && (bytes[i + 2] & 0xFF) == 0xFF) {
                int end = bytes.length;
                for (int j = bytes.length - 2; j >= i + 3; j--) {
                    if ((bytes[j] & 0xFF) == 0xFF && (bytes[j + 1] & 0xFF) == 0xD9) {
                        end = j + 2;
                        break;
                    }
                }
                byte[] out = new byte[end - i];
                System.arraycopy(bytes, i, out, 0, out.length);
                return out;
            }
        }
        for (int i = 0; i <= bytes.length - 8; i++) {
            if (bytes[i] == 0x00 && bytes[i + 1] == 0x00 && bytes[i + 2] == 0x00 && bytes[i + 3] == 0x0C
                    && bytes[i + 4] == 0x6A && bytes[i + 5] == 0x50 && bytes[i + 6] == 0x20 && bytes[i + 7] == 0x20) {
                byte[] out = new byte[bytes.length - i];
                System.arraycopy(bytes, i, out, 0, out.length);
                return out;
            }
        }
        for (int i = 0; i <= bytes.length - 4; i++) {
            if ((bytes[i] & 0xFF) == 0xFF && (bytes[i + 1] & 0xFF) == 0x4F
                    && (bytes[i + 2] & 0xFF) == 0xFF && (bytes[i + 3] & 0xFF) == 0x51) {
                byte[] out = new byte[bytes.length - i];
                System.arraycopy(bytes, i, out, 0, out.length);
                return out;
            }
        }
        return null;
    }

    static boolean matchesChipPhoto(byte[] chipBytes, byte[] dg2PhotoBytes) {
        if (chipBytes == null || chipBytes.length == 0 || dg2PhotoBytes == null || dg2PhotoBytes.length == 0) {
            return false;
        }
        if (MessageDigest.isEqual(sha256Raw(chipBytes), sha256Raw(dg2PhotoBytes))) {
            return true;
        }
        // Cho phép trường hợp client Flutter re-encode cùng 1 ảnh sang PNG (vẫn giữ nguyên nội dung điểm ảnh)
        try {
            BufferedImage imgA = ImageIO.read(new ByteArrayInputStream(chipBytes));
            BufferedImage imgB = ImageIO.read(new ByteArrayInputStream(dg2PhotoBytes));
            if (imgA == null || imgB == null) {
                return false;
            }
            if (imgA.getWidth() != imgB.getWidth() || imgA.getHeight() != imgB.getHeight()) {
                double ratioA = (double) imgA.getWidth() / imgA.getHeight();
                double ratioB = (double) imgB.getWidth() / imgB.getHeight();
                if (Math.abs(ratioA - ratioB) > 0.05) {
                    return false;
                }
            }
            BufferedImage normA = resizeGray32(imgA);
            BufferedImage normB = resizeGray32(imgB);
            double totalDiff = 0.0;
            for (int y = 0; y < 32; y++) {
                for (int x = 0; x < 32; x++) {
                    int lumA = normA.getRGB(x, y) & 0xFF;
                    int lumB = normB.getRGB(x, y) & 0xFF;
                    totalDiff += Math.abs(lumA - lumB);
                }
            }
            double mad = totalDiff / (32.0 * 32.0);
            return mad <= MAX_REENCODED_IMAGE_MAD;
        } catch (Exception e) {
            return false;
        }
    }

    private static BufferedImage resizeGray32(BufferedImage src) {
        BufferedImage dst = new BufferedImage(32, 32, BufferedImage.TYPE_BYTE_GRAY);
        Graphics2D g = dst.createGraphics();
        try {
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
            g.drawImage(src, 0, 0, 32, 32, null);
        } finally {
            g.dispose();
        }
        return dst;
    }

    private static Map<Integer, byte[]> decodeDataGroups(Object raw) {
        Map<Integer, byte[]> result = new LinkedHashMap<>();
        if (!(raw instanceof Map<?, ?> map)) {
            return result;
        }
        for (Map.Entry<?, ?> entry : map.entrySet()) {
            if (entry.getKey() == null) continue;
            Integer dgNum = parseDgNumber(entry.getKey().toString());
            byte[] bytes = decodeBase64Field(entry.getValue());
            if (dgNum != null && bytes != null && bytes.length > 0) {
                result.put(dgNum, bytes);
            }
        }
        return result;
    }

    private static Integer parseDgNumber(String key) {
        String clean = key.trim().toUpperCase(Locale.ROOT);
        if (clean.startsWith("DG")) {
            clean = clean.substring(2);
        }
        try {
            int n = Integer.parseInt(clean);
            return (n >= 1 && n <= 16) ? n : null;
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private static byte[] decodeBase64Field(Object value) {
        if (!(value instanceof String s) || s.isBlank()) {
            return null;
        }
        try {
            return Base64.getDecoder().decode(s.replaceAll("\\s+", ""));
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static String normalizeDigestAlgorithm(String alg) {
        if (alg == null || alg.isBlank()) return "SHA-256";
        String upper = alg.trim().toUpperCase(Locale.ROOT);
        return switch (upper) {
            case "SHA256", "2.16.840.1.101.3.4.2.1" -> "SHA-256";
            case "SHA384", "2.16.840.1.101.3.4.2.2" -> "SHA-384";
            case "SHA512", "2.16.840.1.101.3.4.2.3" -> "SHA-512";
            case "SHA1", "1.3.14.3.2.26" -> "SHA-1";
            default -> alg;
        };
    }

    private static byte[] sha256Raw(byte[] data) {
        try {
            return MessageDigest.getInstance("SHA-256").digest(data);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private static String sha256Hex(byte[] data) {
        return HexFormat.of().formatHex(sha256Raw(data));
    }

    private static String computeCertSha256(X509Certificate cert) {
        try {
            return sha256Hex(cert.getEncoded());
        } catch (Exception e) {
            return null;
        }
    }

    private static String truncate(String s, int maxLen) {
        if (s == null) return null;
        return s.length() <= maxLen ? s : s.substring(0, maxLen);
    }
}
