package com.fintech.ekyc.nfc;

import com.fintech.ekyc.config.EkycProperties;
import jakarta.annotation.PostConstruct;
import lombok.extern.slf4j.Slf4j;
import org.bouncycastle.jce.provider.BouncyCastleProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.Resource;
import org.springframework.core.io.support.PathMatchingResourcePatternResolver;
import org.springframework.stereotype.Component;

import java.io.ByteArrayInputStream;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyStore;
import java.security.Security;
import java.security.cert.Certificate;
import java.security.cert.CertificateFactory;
import java.security.cert.TrustAnchor;
import java.security.cert.X509Certificate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.Enumeration;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.stream.Stream;

/**
 * Nạp và quản lý kho chứng thư gốc CSCA (Country Signing Certification Authority)
 * phục vụ xác thực chuỗi PKIX CSCA → DSC trong Passive Authentication.
 */
@Slf4j
@Component
public class CscaTrustStoreProvider {

    private final EkycProperties properties;
    private final List<X509Certificate> trustedCertificates = new CopyOnWriteArrayList<>();

    @Autowired
    public CscaTrustStoreProvider(EkycProperties properties) {
        this.properties = properties;
        ensureBouncyCastleProvider();
    }

    public CscaTrustStoreProvider(Collection<X509Certificate> initialRoots) {
        this.properties = new EkycProperties();
        ensureBouncyCastleProvider();
        if (initialRoots != null) {
            this.trustedCertificates.addAll(initialRoots);
        }
    }

    public static void ensureBouncyCastleProvider() {
        if (Security.getProvider(BouncyCastleProvider.PROVIDER_NAME) == null) {
            Security.addProvider(new BouncyCastleProvider());
        }
    }

    @PostConstruct
    public synchronized void reload() {
        trustedCertificates.clear();
        String configuredPath = properties.getNfc().getCsca().getTrustStorePath();
        if (configuredPath == null || configuredPath.isBlank()) {
            log.warn("Chưa cấu hình ekyc.nfc.csca.trust-store-path; CSCA trust store đang trống.");
            return;
        }
        String path = configuredPath.trim();
        try {
            if (path.startsWith("classpath:") || path.startsWith("classpath*:")) {
                loadFromClasspath(path);
            } else {
                loadFromFilesystem(Path.of(path));
            }
            log.info("Đã nạp {} chứng thư CSCA từ {}", trustedCertificates.size(), path);
        } catch (Exception e) {
            log.warn("Không thể nạp CSCA từ {}: {}", path, e.getMessage());
        }
    }

    public synchronized void setTrustedCertificates(Collection<X509Certificate> certs) {
        trustedCertificates.clear();
        if (certs != null) {
            trustedCertificates.addAll(certs);
        }
    }

    public synchronized void addTrustedCertificate(X509Certificate cert) {
        if (cert != null) {
            trustedCertificates.add(cert);
        }
    }

    public List<X509Certificate> getCertificates() {
        return Collections.unmodifiableList(new ArrayList<>(trustedCertificates));
    }

    public Set<TrustAnchor> getTrustAnchors() {
        Set<TrustAnchor> anchors = new LinkedHashSet<>();
        for (X509Certificate cert : trustedCertificates) {
            anchors.add(new TrustAnchor(cert, null));
        }
        return Collections.unmodifiableSet(anchors);
    }

    private void loadFromClasspath(String base) throws IOException {
        PathMatchingResourcePatternResolver resolver = new PathMatchingResourcePatternResolver();
        String normalized = base.endsWith("/") ? base.substring(0, base.length() - 1) : base;
        List<String> patterns = isCertOrStoreFile(normalized)
                ? List.of(normalized)
                : List.of(
                        normalized + "/*.cer",
                        normalized + "/*.crt",
                        normalized + "/*.der",
                        normalized + "/*.pem",
                        normalized + "/*.p12",
                        normalized + "/*.jks");
        for (String pattern : patterns) {
            try {
                Resource[] resources = resolver.getResources(pattern);
                for (Resource res : resources) {
                    if (res.exists() && res.isReadable()) {
                        try (InputStream is = res.getInputStream()) {
                            loadStream(res.getFilename(), is);
                        }
                    }
                }
            } catch (IOException ignored) {
                // Thư mục classpath chưa có cert — an toàn khi startup
            }
        }
    }

    private void loadFromFilesystem(Path path) throws IOException {
        if (!Files.exists(path)) {
            log.debug("Thư mục/file CSCA {} chưa tồn tại trên filesystem.", path);
            return;
        }
        if (Files.isDirectory(path)) {
            try (Stream<Path> walk = Files.list(path)) {
                walk.filter(Files::isRegularFile)
                        .filter(p -> isCertOrStoreFile(p.getFileName().toString()))
                        .forEach(file -> {
                            try (InputStream is = Files.newInputStream(file)) {
                                loadStream(file.getFileName().toString(), is);
                            } catch (Exception e) {
                                log.warn("Bỏ qua file CSCA lỗi {}: {}", file, e.getMessage());
                            }
                        });
            }
        } else {
            try (InputStream is = Files.newInputStream(path)) {
                loadStream(path.getFileName().toString(), is);
            }
        }
    }

    private void loadStream(String filename, InputStream is) {
        String lower = filename != null ? filename.toLowerCase(Locale.ROOT) : "";
        try {
            byte[] raw = is.readAllBytes();
            if (raw.length == 0) return;

            if (lower.endsWith(".p12") || lower.endsWith(".pfx") || lower.endsWith(".jks")) {
                String type = lower.endsWith(".jks") ? "JKS" : "PKCS12";
                KeyStore ks = KeyStore.getInstance(type);
                ks.load(new ByteArrayInputStream(raw), new char[0]);
                Enumeration<String> aliases = ks.aliases();
                while (aliases.hasMoreElements()) {
                    Certificate c = ks.getCertificate(aliases.nextElement());
                    if (c instanceof X509Certificate x509) {
                        trustedCertificates.add(x509);
                    }
                }
                return;
            }

            CertificateFactory cf = CertificateFactory.getInstance("X.509", "BC");
            String text = new String(raw, StandardCharsets.UTF_8);
            if (text.contains("-----BEGIN CERTIFICATE-----")) {
                Collection<? extends Certificate> certs = cf.generateCertificates(new ByteArrayInputStream(raw));
                for (Certificate c : certs) {
                    if (c instanceof X509Certificate x509) {
                        trustedCertificates.add(x509);
                    }
                }
            } else {
                Certificate cert = cf.generateCertificate(new ByteArrayInputStream(raw));
                if (cert instanceof X509Certificate x509) {
                    trustedCertificates.add(x509);
                }
            }
        } catch (Exception e) {
            log.warn("Không thể đọc chứng thư CSCA {}: {}", filename, e.getMessage());
        }
    }

    private static boolean isCertOrStoreFile(String name) {
        String lower = name.toLowerCase(Locale.ROOT);
        return lower.endsWith(".cer")
                || lower.endsWith(".crt")
                || lower.endsWith(".der")
                || lower.endsWith(".pem")
                || lower.endsWith(".p12")
                || lower.endsWith(".pfx")
                || lower.endsWith(".jks");
    }
}
