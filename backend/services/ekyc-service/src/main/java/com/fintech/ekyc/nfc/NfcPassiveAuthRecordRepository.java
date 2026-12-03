package com.fintech.ekyc.nfc;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface NfcPassiveAuthRecordRepository extends JpaRepository<NfcPassiveAuthRecordEntity, String> {
    List<NfcPassiveAuthRecordEntity> findAllByOrderByCreatedAtDesc();
}
