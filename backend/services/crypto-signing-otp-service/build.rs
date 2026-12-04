fn main() -> Result<(), Box<dyn std::error::Error>> {
    println!("cargo:rerun-if-changed=proto/crypto/v1/crypto.proto");
    tonic_build::configure()
        .build_server(true)
        .build_client(true)
        .compile_protos(&["proto/crypto/v1/crypto.proto"], &["proto"])?;
    Ok(())
}
