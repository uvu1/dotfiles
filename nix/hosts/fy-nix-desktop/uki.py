def uki_entry(spec, gen):
    from pathlib import Path

    if spec.initrdSecrets or spec.specialisations or spec.xen or not spec.initrd:
        raise RuntimeError('Unsupported native UKI bootspec')
    if not config('secureBoot', 'enable') or not config('enrollConfig'):
        raise RuntimeError('Signed Limine with enrolled configuration required')
    systemd = Path('@systemd@')
    sb = Path('@sbsigntool@/bin')
    db = Path('/var/lib/sbctl/keys/db')
    pcr = Path('/var/lib/native-uki')
    cmdline = ' '.join(['init=' + spec.init] + spec.kernelParams)
    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp) / 'unsigned.efi'
        signed = Path(tmp) / 'signed.efi'
        subprocess.run([
            systemd / 'ukify', 'build', '--tools', systemd,
            '--stub', systemd / 'boot/efi/linuxx64.efi.stub',
            '--linux', spec.kernel, '--initrd', spec.initrd, '--cmdline', cmdline,
            '--os-release', '@' + spec.toplevel + '/etc/os-release',
            '--pcr-private-key', pcr / 'pcr.key', '--pcr-public-key', pcr / 'pcr.pub',
            '--phases', 'enter-initrd', '--pcr-banks', 'sha256', '--output', raw,
        ], check=True)
        subprocess.run([sb / 'sbsign', '--key', db / 'db.key', '--cert', db / 'db.pem',
                        '--output', signed, raw], check=True)
        subprocess.run([sb / 'sbverify', '--cert', db / 'db.pem', signed], check=True)
        digest = hashlib.blake2b(signed.read_bytes()).hexdigest()
        name = 'native-' + digest[:32] + '.efi'
        target = Path(limine_install_dir) / name
        if not target.exists() or hashlib.blake2b(target.read_bytes()).hexdigest() != digest:
            shutil.copyfile(signed, target.with_suffix('.tmp'))
            os.replace(target.with_suffix('.tmp'), target)
        paths[str(target)] = True
    return f'//Generation {gen} (UKI)\nprotocol: efi\npath: boot():/limine/{name}#{digest}\n'
