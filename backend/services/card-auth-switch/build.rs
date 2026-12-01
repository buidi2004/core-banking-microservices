fn main() -> Result<(), Box<dyn std::error::Error>> {
    println!("cargo:rerun-if-changed=proto/card/v1/card.proto");
    println!("cargo:rerun-if-changed=proto/card/v1/switch.proto");

    tonic_build::configure()
        .build_server(true)
        .build_client(false)
        .compile_protos(&["proto/card/v1/switch.proto"], &["proto"])?;

    Ok(())
}
