package com.fintech.ekyc.nfc;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.port.PassiveAuthenticationPort;
import com.fintech.ekyc.port.PassiveAuthenticationPort.PassiveAuthResult;
import org.bouncycastle.asn1.x500.X500Name;
import org.bouncycastle.asn1.x509.BasicConstraints;
import org.bouncycastle.asn1.x509.Extension;
import org.bouncycastle.asn1.x509.KeyUsage;
import org.bouncycastle.cert.X509CertificateHolder;
import org.bouncycastle.cert.jcajce.JcaX509CertificateConverter;
import org.bouncycastle.cert.jcajce.JcaX509ExtensionUtils;
import org.bouncycastle.cert.jcajce.JcaX509v3CertificateBuilder;
import org.bouncycastle.jce.provider.BouncyCastleProvider;
import org.bouncycastle.operator.ContentSigner;
import org.bouncycastle.operator.jcajce.JcaContentSignerBuilder;
import org.jmrtd.lds.SODFile;
import org.jmrtd.lds.icao.DG1File;
import org.jmrtd.lds.icao.DG2File;
import org.jmrtd.lds.icao.MRZInfo;
import org.jmrtd.lds.iso19794.FaceImageInfo;
import org.jmrtd.lds.iso19794.FaceInfo;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.test.context.ActiveProfiles;

import javax.imageio.ImageIO;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.math.BigInteger;
import java.nio.charset.StandardCharsets;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.MessageDigest;
import java.security.Security;
import java.security.cert.X509Certificate;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Base64;
import java.util.Date;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.mock;

@SpringBootTest
@ActiveProfiles("test")
class PassiveAuthenticationServiceTest {

    @Autowired
    private PassiveAuthenticationPort wiredPort;
    @Autowired
    private NfcPassiveAuthRecordRepository recordRepository;

    @MockBean
    private RabbitTemplate rabbitTemplate;
    @MockBean
    private StringRedisTemplate redisTemplate;
    @MockBean
    private KafkaTemplate<String, Object> kafkaTemplate;

    private static KeyPair cscaKeyPair;
    private static X509Certificate cscaCert;
    private static KeyPair dscKeyPair;
    private static X509Certificate dscCert;
    private static KeyPair rogueCscaKeyPair;
    private static KeyPair rogueDscKeyPair;
    private static X509Certificate rogueDscCert;

    private EkycProperties properties;
    private CscaTrustStoreProvider trustStoreProvider;
    private PassiveAuthenticationService service;

    @BeforeAll
    static void initPkiHierarchy() throws Exception {
        if (Security.getProvider("BC") == null) {
            Security.addProvider(new BouncyCastleProvider());
        }
        cscaKeyPair = generateRsaKeyPair();
        cscaCert = createCert(
                "CN=Vietnam CSCA Root, C=VN",
                cscaKeyPair,
                "CN=Vietnam CSCA Root, C=VN",
                cscaKeyPair,
                true);

        dscKeyPair = generateRsaKeyPair();
        dscCert = createCert(
                "CN=Vietnam DSC 2026, C=VN",
                dscKeyPair,
                "CN=Vietnam CSCA Root, C=VN",
                cscaKeyPair,
                false);

        rogueCscaKeyPair = generateRsaKeyPair();
        rogueDscKeyPair = generateRsaKeyPair();
        rogueDscCert = createCert(
                "CN=Untrusted Rogue DSC, C=XX",
                rogueDscKeyPair,
                "CN=Untrusted Rogue CA, C=XX",
                rogueCscaKeyPair,
                false);
    }

    @BeforeEach
    void setupService() {
        properties = new EkycProperties();
        properties.getNfc().getCsca().setEnabled(true);
        properties.getNfc().getCsca().setStrictMode(true);
        properties.getNfc().getCsca().setVerifyChipPhotoMatch(true);

        trustStoreProvider = new CscaTrustStoreProvider(List.of(cscaCert));
        service = new PassiveAuthenticationService(
                properties,
                trustStoreProvider,
                recordRepository);
    }

    @Test
    void primaryBeanOverridesGate0FallbackAndFlywayV2PersistsRecords() {
        assertInstanceOf(PassiveAuthenticationService.class, wiredPort);
        assertNotNull(recordRepository);
    }

    @Test
    void verify_returnsVerified_forValidCscaDscSodAndMatchingChipPhoto() throws Exception {
        byte[] realPhoto = createSolidJpeg(120, 160, Color.BLUE);
        SignedChipFixture fixture = buildSignedFixture(realPhoto, dscKeyPair, dscCert);

        PassiveAuthResult res = service.verify(fixture.paEvidence(), Map.of(), realPhoto);

        assertTrue(res.passed(), () -> "Expected VERIFIED but got: " + res.errorCode() + " - " + res.errorMessage());
        assertEquals(PassiveAuthenticationPort.Status.VERIFIED, res.status());
        assertNull(res.errorCode());
        assertTrue(res.dscSubject().contains("Vietnam DSC 2026"));
        assertTrue(res.cscaSubject().contains("Vietnam CSCA Root"));
        assertTrue(res.verifiedDataGroups().containsAll(List.of("DG1", "DG2", "DG13")));
        assertFalse(recordRepository.findAllByOrderByCreatedAtDesc().isEmpty());
    }

    @Test
    void verify_returnsTampered_whenDg13ContentIsModifiedAfterSigning() throws Exception {
        byte[] realPhoto = createSolidJpeg(120, 160, Color.GREEN);
        SignedChipFixture fixture = buildSignedFixture(realPhoto, dscKeyPair, dscCert);

        byte[] tamperedDg13 = fixture.dg13Bytes().clone();
        tamperedDg13[tamperedDg13.length - 1] ^= 0x01;

        @SuppressWarnings("unchecked")
        Map<String, String> modifiedDgs = new LinkedHashMap<>((Map<String, String>) fixture.paEvidence().get("dataGroups"));
        modifiedDgs.put("DG13", Base64.getEncoder().encodeToString(tamperedDg13));

        Map<String, Object> tamperedEvidence = new LinkedHashMap<>(fixture.paEvidence());
        tamperedEvidence.put("dataGroups", modifiedDgs);

        PassiveAuthResult res = service.verify(tamperedEvidence, Map.of(), realPhoto);

        assertFalse(res.passed());
        assertEquals(PassiveAuthenticationPort.Status.TAMPERED, res.status());
        assertEquals("EKYC_NFC_DG_HASH_MISMATCH", res.errorCode());
    }

    @Test
    void verify_returnsTampered_whenEfSodSignatureBytesAreCorrupted() throws Exception {
        byte[] realPhoto = createSolidJpeg(120, 160, Color.CYAN);
        SignedChipFixture fixture = buildSignedFixture(realPhoto, dscKeyPair, dscCert);

        byte[] corruptedSod = fixture.sodBytes().clone();
        corruptedSod[corruptedSod.length - 10] ^= 0x5A;

        Map<String, Object> corruptedEvidence = new LinkedHashMap<>(fixture.paEvidence());
        corruptedEvidence.put("sodBytes", Base64.getEncoder().encodeToString(corruptedSod));

        PassiveAuthResult res = service.verify(corruptedEvidence, Map.of(), realPhoto);

        assertFalse(res.passed());
        assertTrue(
                res.status() == PassiveAuthenticationPort.Status.TAMPERED
                        || res.status() == PassiveAuthenticationPort.Status.INVALID_EVIDENCE);
    }

    @Test
    void verify_returnsUntrustedCsca_whenDscNotSignedByTrustedCscaOrTrustStoreEmpty() throws Exception {
        byte[] realPhoto = createSolidJpeg(120, 160, Color.ORANGE);
        SignedChipFixture rogueFixture = buildSignedFixture(realPhoto, rogueDscKeyPair, rogueDscCert);

        PassiveAuthResult resRogue = service.verify(rogueFixture.paEvidence(), Map.of(), realPhoto);
        assertFalse(resRogue.passed());
        assertEquals(PassiveAuthenticationPort.Status.UNTRUSTED_CSCA, resRogue.status());
        assertEquals("EKYC_NFC_UNTRUSTED_CSCA", resRogue.errorCode());

        // Empty CSCA trust store must also reject valid DSC
        trustStoreProvider.setTrustedCertificates(List.of());
        SignedChipFixture validFixture = buildSignedFixture(realPhoto, dscKeyPair, dscCert);
        PassiveAuthResult resEmpty = service.verify(validFixture.paEvidence(), Map.of(), realPhoto);
        assertFalse(resEmpty.passed());
        assertEquals(PassiveAuthenticationPort.Status.UNTRUSTED_CSCA, resEmpty.status());
    }

    @Test
    void verify_returnsPhotoMismatch_whenAttackerSwapsChipPhoto() throws Exception {
        byte[] genuineDg2Photo = createSolidJpeg(120, 160, new Color(20, 40, 200));
        byte[] attackerSwappedPhoto = createSolidJpeg(120, 160, new Color(230, 220, 30));
        SignedChipFixture fixture = buildSignedFixture(genuineDg2Photo, dscKeyPair, dscCert);

        PassiveAuthResult res = service.verify(fixture.paEvidence(), Map.of(), attackerSwappedPhoto);

        assertFalse(res.passed());
        assertEquals(PassiveAuthenticationPort.Status.PHOTO_MISMATCH, res.status());
        assertEquals("EKYC_NFC_CHIP_PHOTO_MISMATCH", res.errorCode());
    }

    @Test
    void verify_nonStrictEmptyCsca_passesIntegrityChecksAndStillRejectsTamperedDataOrPhoto() throws Exception {
        properties.getNfc().getCsca().setStrictMode(false);
        trustStoreProvider.setTrustedCertificates(List.of());

        byte[] realPhoto = createSolidJpeg(120, 160, Color.MAGENTA);
        SignedChipFixture fixture = buildSignedFixture(realPhoto, dscKeyPair, dscCert);

        PassiveAuthResult ok = service.verify(fixture.paEvidence(), Map.of(), realPhoto);
        assertTrue(ok.passed());
        assertEquals(PassiveAuthenticationPort.Status.SKIPPED, ok.status());
        assertEquals("CSCA_TRUST_STORE_EMPTY", ok.errorCode());
        assertEquals(true, ok.diagnostics().get("sodSignatureValid"));
        assertEquals(false, ok.diagnostics().get("cscaVerified"));

        byte[] tamperedDg13 = fixture.dg13Bytes().clone();
        tamperedDg13[tamperedDg13.length - 1] ^= 0x02;
        @SuppressWarnings("unchecked")
        Map<String, String> modDgs = new LinkedHashMap<>((Map<String, String>) fixture.paEvidence().get("dataGroups"));
        modDgs.put("DG13", Base64.getEncoder().encodeToString(tamperedDg13));
        Map<String, Object> tampered = new LinkedHashMap<>(fixture.paEvidence());
        tampered.put("dataGroups", modDgs);

        PassiveAuthResult badDg = service.verify(tampered, Map.of(), realPhoto);
        assertFalse(badDg.passed());
        assertEquals(PassiveAuthenticationPort.Status.TAMPERED, badDg.status());
        assertEquals("EKYC_NFC_DG_HASH_MISMATCH", badDg.errorCode());

        byte[] wrongPhoto = createSolidJpeg(120, 160, Color.YELLOW);
        PassiveAuthResult badPhoto = service.verify(fixture.paEvidence(), Map.of(), wrongPhoto);
        assertFalse(badPhoto.passed());
        assertEquals(PassiveAuthenticationPort.Status.PHOTO_MISMATCH, badPhoto.status());
    }

    // ------------------------------------------------------------------

    private record SignedChipFixture(
            byte[] sodBytes,
            byte[] dg1Bytes,
            byte[] dg2Bytes,
            byte[] dg13Bytes,
            Map<String, Object> paEvidence
    ) {}

    private static SignedChipFixture buildSignedFixture(
            byte[] portraitJpeg,
            KeyPair signerKeyPair,
            X509Certificate signerCert) throws Exception {
        MRZInfo mrz = MRZInfo.createTD1MRZInfo(
                "ID", "VNM", "NGUYEN", "VAN AN",
                "099000123", "VNM", "990101", "M", "350101", "079099000123", "");
        byte[] dg1Bytes = new DG1File(mrz).getEncoded();

        FaceImageInfo faceImg = new FaceImageInfo(
                net.sf.scuba.data.Gender.MALE,
                FaceImageInfo.EyeColor.BLACK,
                0,
                FaceImageInfo.HAIR_COLOR_BLACK,
                FaceImageInfo.EXPRESSION_NEUTRAL,
                new int[]{0, 0, 0},
                new int[]{0, 0, 0},
                FaceImageInfo.SOURCE_TYPE_STATIC_PHOTO_DIGITAL_CAM,
                FaceImageInfo.IMAGE_COLOR_SPACE_RGB24,
                FaceImageInfo.IMAGE_DATA_TYPE_JPEG,
                0,
                0,
                new FaceImageInfo.FeaturePoint[0],
                120,
                160,
                new ByteArrayInputStream(portraitJpeg),
                portraitJpeg.length,
                FaceImageInfo.IMAGE_DATA_TYPE_JPEG);
        byte[] dg2Bytes = new DG2File(List.of(new FaceInfo(List.of(faceImg)))).getEncoded();

        byte[] dg13Bytes = new byte[]{0x6D, 0x0E, 0x0C, 0x0C, '0', '7', '9', '0', '9', '9', '0', '0', '0', '1', '2', '3'};

        MessageDigest sha256 = MessageDigest.getInstance("SHA-256");
        Map<Integer, byte[]> hashes = new LinkedHashMap<>();
        hashes.put(1, sha256.digest(dg1Bytes));
        hashes.put(2, sha256.digest(dg2Bytes));
        hashes.put(13, sha256.digest(dg13Bytes));

        SODFile sodFile = new SODFile(
                "SHA-256",
                "SHA256withRSA",
                hashes,
                signerKeyPair.getPrivate(),
                signerCert);
        byte[] sodBytes = sodFile.getEncoded();

        Map<String, String> dataGroupsB64 = new LinkedHashMap<>();
        dataGroupsB64.put("DG1", Base64.getEncoder().encodeToString(dg1Bytes));
        dataGroupsB64.put("DG2", Base64.getEncoder().encodeToString(dg2Bytes));
        dataGroupsB64.put("DG13", Base64.getEncoder().encodeToString(dg13Bytes));

        Map<String, Object> paEvidence = new LinkedHashMap<>();
        paEvidence.put("format", "ICAO_9303_PA_V1");
        paEvidence.put("sodBytes", Base64.getEncoder().encodeToString(sodBytes));
        paEvidence.put("dataGroups", dataGroupsB64);

        return new SignedChipFixture(sodBytes, dg1Bytes, dg2Bytes, dg13Bytes, paEvidence);
    }

    private static KeyPair generateRsaKeyPair() throws Exception {
        KeyPairGenerator kpg = KeyPairGenerator.getInstance("RSA", "BC");
        kpg.initialize(2048);
        return kpg.generateKeyPair();
    }

    private static X509Certificate createCert(
            String subjectDn,
            KeyPair subjectKeyPair,
            String issuerDn,
            KeyPair issuerKeyPair,
            boolean isCa) throws Exception {
        Instant now = Instant.now();
        Date notBefore = Date.from(now.minus(1, ChronoUnit.DAYS));
        Date notAfter = Date.from(now.plus(365, ChronoUnit.DAYS));
        BigInteger serial = BigInteger.valueOf(Math.abs(subjectDn.hashCode()) + 100L);

        JcaX509v3CertificateBuilder builder = new JcaX509v3CertificateBuilder(
                new X500Name(issuerDn),
                serial,
                notBefore,
                notAfter,
                new X500Name(subjectDn),
                subjectKeyPair.getPublic());

        JcaX509ExtensionUtils extUtils = new JcaX509ExtensionUtils();
        builder.addExtension(Extension.subjectKeyIdentifier, false, extUtils.createSubjectKeyIdentifier(subjectKeyPair.getPublic()));
        builder.addExtension(Extension.authorityKeyIdentifier, false, extUtils.createAuthorityKeyIdentifier(issuerKeyPair.getPublic()));
        builder.addExtension(Extension.basicConstraints, true, new BasicConstraints(isCa));
        builder.addExtension(
                Extension.keyUsage,
                true,
                new KeyUsage(isCa ? (KeyUsage.keyCertSign | KeyUsage.cRLSign) : KeyUsage.digitalSignature));

        ContentSigner signer = new JcaContentSignerBuilder("SHA256withRSA")
                .setProvider("BC")
                .build(issuerKeyPair.getPrivate());
        X509CertificateHolder holder = builder.build(signer);
        return new JcaX509CertificateConverter().setProvider("BC").getCertificate(holder);
    }

    private static byte[] createSolidJpeg(int w, int h, Color color) throws Exception {
        BufferedImage img = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = img.createGraphics();
        try {
            g.setColor(color);
            g.fillRect(0, 0, w, h);
        } finally {
            g.dispose();
        }
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(img, "jpg", out);
        return out.toByteArray();
    }
}
