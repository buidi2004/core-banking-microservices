package com.fintech.ekyc.attestation;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.port.CameraAttestationPort.CameraAttestationResult;
import com.fintech.ekyc.port.CameraAttestationPort.Status;
import org.junit.jupiter.api.Test;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

class CameraAttestationValidatorTest {

    private CameraAttestationValidator createValidator(boolean strictMode, boolean rejectEmulator) {
        EkycProperties props = new EkycProperties();
        props.getCamera().getAttestation().setEnabled(true);
        props.getCamera().getAttestation().setStrictMode(strictMode);
        props.getCamera().getAttestation().setRequireFrontLens(true);
        props.getCamera().getAttestation().setRejectExternalOrVirtual(true);
        props.getCamera().getAttestation().setRejectEmulator(rejectEmulator);
        props.getCamera().getAttestation().setMinTimestampSamples(2);
        return new CameraAttestationValidator(props);
    }

    private Map<String, Object> validAndroidAttestation() {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("schemaVersion", 1);
        map.put("platform", "android");
        map.put("cameraId", "1");
        map.put("lensFacing", "FRONT");
        map.put("deviceType", "BUILT_IN_FRONT");
        map.put("hardwareLevel", "FULL");
        map.put("isVirtualOrExternal", false);
        map.put("isEmulator", false);
        map.put("isDebuggerConnected", false);
        map.put("suspiciousHooksDetected", false);
        map.put("hookIndicators", List.of());
        map.put("sensorTimestampsNs", List.of(
                100_000_000_000L,
                100_340_500_000L,
                100_720_100_000L,
                101_190_900_000L
        ));
        map.put("exposureTimesNs", List.of(16_600_000L, 16_700_000L, 16_500_000L, 16_650_000L));
        map.put("isoValues", List.of(200, 205, 198, 201));
        return map;
    }

    @Test
    void skipsWhenNullInNonStrictModeAndRejectsInStrictMode() {
        CameraAttestationValidator nonStrict = createValidator(false, false);
        CameraAttestationResult skipped = nonStrict.validate(null, 1, "EKYC_ONBOARDING");
        assertTrue(skipped.passed());
        assertEquals(Status.SKIPPED, skipped.status());

        CameraAttestationValidator strict = createValidator(true, true);
        CameraAttestationResult missing = strict.validate(null, 1, "EKYC_ONBOARDING");
        assertFalse(missing.passed());
        assertEquals(Status.REJECTED, missing.status());
        assertEquals("EKYC_CAMERA_ATTESTATION_MISSING", missing.errorCode());
    }

    @Test
    void verifiesAuthenticAndroidAndIosAttestations() {
        CameraAttestationValidator strict = createValidator(true, true);

        CameraAttestationResult androidRes = strict.validate(validAndroidAttestation(), 3, "EKYC_ONBOARDING");
        assertTrue(androidRes.passed());
        assertEquals(Status.VERIFIED, androidRes.status());

        Map<String, Object> iosAttestation = validAndroidAttestation();
        iosAttestation.put("platform", "ios");
        iosAttestation.put("deviceType", "BUILT_IN_TRUEDEPTH");
        iosAttestation.put("hardwareLevel", "AVFOUNDATION");
        CameraAttestationResult iosRes = strict.validate(iosAttestation, 3, "TRANSACTION_QD2345");
        assertTrue(iosRes.passed());
        assertEquals(Status.VERIFIED, iosRes.status());
    }

    @Test
    void rejectsBackCameraAndVirtualOrExternalSources() {
        CameraAttestationValidator validator = createValidator(false, false);

        Map<String, Object> backCam = validAndroidAttestation();
        backCam.put("lensFacing", "BACK");
        CameraAttestationResult backRes = validator.validate(backCam, 2, "EKYC_ONBOARDING");
        assertFalse(backRes.passed());
        assertEquals("EKYC_CAMERA_INVALID_LENS", backRes.errorCode());

        Map<String, Object> virtualCam = validAndroidAttestation();
        virtualCam.put("deviceType", "OBS_VIRTUAL_CAM");
        CameraAttestationResult virtualRes = validator.validate(virtualCam, 2, "EKYC_ONBOARDING");
        assertFalse(virtualRes.passed());
        assertEquals("EKYC_VIRTUAL_CAMERA_DETECTED", virtualRes.errorCode());
    }

    @Test
    void rejectsEmulatorAndHookTampering() {
        CameraAttestationValidator validator = createValidator(true, true);

        Map<String, Object> emulator = validAndroidAttestation();
        emulator.put("isEmulator", true);
        CameraAttestationResult emuRes = validator.validate(emulator, 2, "EKYC_ONBOARDING");
        assertFalse(emuRes.passed());
        assertEquals("EKYC_EMULATOR_CAMERA_BLOCKED", emuRes.errorCode());

        Map<String, Object> hooked = validAndroidAttestation();
        hooked.put("suspiciousHooksDetected", true);
        hooked.put("hookIndicators", List.of("proc_map:frida"));
        CameraAttestationResult hookRes = validator.validate(hooked, 2, "EKYC_ONBOARDING");
        assertFalse(hookRes.passed());
        assertEquals("EKYC_CAMERA_TAMPERING_DETECTED", hookRes.errorCode());
    }

    @Test
    void rejectsNonMonotonicBurstAndSyntheticConstantTimestamps() {
        CameraAttestationValidator validator = createValidator(true, false);

        Map<String, Object> nonMonotonic = validAndroidAttestation();
        nonMonotonic.put("sensorTimestampsNs", List.of(100_000_000_000L, 100_000_000_000L));
        CameraAttestationResult nonMonoRes = validator.validate(nonMonotonic, 1, "EKYC_ONBOARDING");
        assertFalse(nonMonoRes.passed());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED", nonMonoRes.errorCode());

        Map<String, Object> burstTooFast = validAndroidAttestation();
        burstTooFast.put("sensorTimestampsNs", List.of(100_000_000_000L, 100_001_000_000L)); // 1ms span
        CameraAttestationResult burstRes = validator.validate(burstTooFast, 1, "EKYC_ONBOARDING");
        assertFalse(burstRes.passed());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED", burstRes.errorCode());

        Map<String, Object> syntheticConstant = validAndroidAttestation();
        syntheticConstant.put("sensorTimestampsNs", List.of(
                100_000_000_000L,
                100_033_333_333L,
                100_066_666_666L,
                100_099_999_999L
        ));
        CameraAttestationResult synthRes = validator.validate(syntheticConstant, 3, "EKYC_ONBOARDING");
        assertFalse(synthRes.passed());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED", synthRes.errorCode());
    }

    @Test
    void rejectsMalformedOrIncompleteTimestampsInStrictMode() {
        CameraAttestationValidator validator = createValidator(true, false);

        Map<String, Object> badType = validAndroidAttestation();
        badType.put("sensorTimestampsNs", List.of("not-a-timestamp"));
        CameraAttestationResult badRes = validator.validate(badType, 1, "EKYC_ONBOARDING");
        assertFalse(badRes.passed());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED", badRes.errorCode());

        Map<String, Object> incomplete = validAndroidAttestation();
        incomplete.put("sensorTimestampsNs", List.of(100_000_000_000L));
        CameraAttestationResult incRes = validator.validate(incomplete, 1, "EKYC_ONBOARDING");
        assertFalse(incRes.passed());
        assertEquals("EKYC_CAMERA_ATTESTATION_INCOMPLETE", incRes.errorCode());
    }

    @Test
    void nonStrictModeToleratesBurstOrSyntheticJitterOnSlowRealDevices() {
        CameraAttestationValidator nonStrict = createValidator(false, false);

        Map<String, Object> fastBurst = validAndroidAttestation();
        fastBurst.put("sensorTimestampsNs", List.of(100_000_000_000L, 100_001_000_000L));
        fastBurst.put("isoValues", List.of(0, 200));
        CameraAttestationResult res = nonStrict.validate(fastBurst, 1, "EKYC_ONBOARDING");
        assertTrue(res.passed());
        assertEquals(Status.VERIFIED, res.status());
    }

    @Test
    void rejectsAndroidVirtualDisplayOrFrameBindingMismatchInStrictMode() {
        CameraAttestationValidator strict = createValidator(true, false);

        Map<String, Object> virtualDisplay = validAndroidAttestation();
        virtualDisplay.put("virtualDisplayDetected", true);
        CameraAttestationResult vdRes = strict.validate(virtualDisplay, 2, "EKYC_ONBOARDING");
        assertFalse(vdRes.passed());
        assertEquals("EKYC_SCREEN_SHARING_DETECTED", vdRes.errorCode());

        Map<String, Object> mismatchedHashes = validAndroidAttestation();
        mismatchedHashes.put("frameHashes", List.of("only-one-hash"));
        CameraAttestationResult hashRes = strict.validate(mismatchedHashes, 2, "EKYC_ONBOARDING");
        assertFalse(hashRes.passed());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED", hashRes.errorCode());
    }
}
