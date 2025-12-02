
# Minimal TLS ClientHello parser to extract JA3-like fingerprint and SNI (PoC)
import hashlib


def _u16(b, off):
    return (b[off] << 8) | b[off + 1]


def extract_tls_metadata(packet):
    """Attempt to extract TLS ClientHello metadata from a scapy packet (Raw payload).
    Returns a dict with keys: is_client_hello, tls_version, ja3, sni, ciphers, extensions
    This is a best-effort, lightweight parser for ClientHello records; not a full TLS parser.
    """
    try:
        # Support either raw scapy packet or raw bytes
        raw = None
        if hasattr(packet, 'haslayer') and packet.haslayer.__name__:
            try:
                # scapy Raw layer
                raw = bytes(packet.getlayer('Raw').load)
            except Exception:
                # fallback: look for Raw attribute
                try:
                    raw = bytes(packet["Raw"].load)
                except Exception:
                    raw = None
        elif isinstance(packet, (bytes, bytearray)):
            raw = bytes(packet)

        if not raw or len(raw) < 6:
            return {}

        # TLS record layer: ContentType(1)=22 for handshake, Version(2), Length(2)
        if raw[0] != 0x16:
            return {}

        # Handshake starts after 5 bytes
        off = 5
        if off + 4 > len(raw):
            return {}

        hs_type = raw[off]
        # 1 == ClientHello
        if hs_type != 0x01:
            return {}

        # Skip handshake length (3 bytes)
        off += 4

        # Client version (2 bytes)
        if off + 2 > len(raw):
            return {}
        tls_version = _u16(raw, off)
        off += 2

        # Skip random (32)
        off += 32
        if off >= len(raw):
            return {}

        # SessionID
        if off + 1 > len(raw):
            return {}
        sid_len = raw[off]
        off += 1 + sid_len
        if off + 2 > len(raw):
            return {}

        # Cipher Suites
        cs_len = _u16(raw, off)
        off += 2
        ciphers = []
        end_cs = off + cs_len
        while off + 1 < end_cs and off + 1 < len(raw):
            if off + 1 >= len(raw):
                break
            cs = _u16(raw, off)
            ciphers.append(str(cs))
            off += 2

        # Compression methods
        if off + 1 > len(raw):
            return {}
        comp_len = raw[off]
        off += 1 + comp_len

        # Extensions
        extensions = []
        ec_list = []
        ec_point_formats = []
        sni = None

        if off + 2 <= len(raw):
            ext_total = _u16(raw, off)
            off += 2
            ext_end = off + ext_total
            while off + 4 <= len(raw) and off + 4 <= ext_end:
                ext_type = _u16(raw, off)
                ext_len = _u16(raw, off + 2)
                
                extensions.append(str(ext_type))
                
                # SNI Extension (0x0000)
                if ext_type == 0:
                    # Skip list length (2) + type (1) + length (2)
                    if off + 9 <= len(raw):
                        sni_len = _u16(raw, off + 7)
                        if off + 9 + sni_len <= len(raw):
                            sni = raw[off + 9 : off + 9 + sni_len].decode('utf-8', errors='ignore')

                # Supported Groups (Elliptic Curves) (0x000a)
                elif ext_type == 10:
                    if off + 6 <= len(raw):
                        ec_len = _u16(raw, off + 4)
                        ec_off = off + 6
                        while ec_off + 2 <= off + 4 + ext_len:
                            ec = _u16(raw, ec_off)
                            ec_list.append(str(ec))
                            ec_off += 2

                # EC Point Formats (0x000b)
                elif ext_type == 11:
                    if off + 5 <= len(raw):
                        ec_pf_len = raw[off + 4]
                        ec_pf_off = off + 5
                        while ec_pf_off < off + 4 + ext_len:
                            ec_point_formats.append(str(raw[ec_pf_off]))
                            ec_pf_off += 1

                off += 4 + ext_len

        # Construct JA3 Fingerprint
        # JA3 = SSLVersion,Cipher,SSLExtension,EllipticCurve,EllipticCurvePointFormat
        ja3_string = ",".join([
            str(tls_version),
            "-".join(ciphers),
            "-".join(extensions),
            "-".join(ec_list),
            "-".join(ec_point_formats)
        ])
        
        ja3_hash = hashlib.md5(ja3_string.encode()).hexdigest()

        return {
            "is_client_hello": True,
            "tls_version": tls_version,
            "ja3": ja3_hash,
            "ja3_string": ja3_string,
            "sni": sni,
            "ciphers": ciphers,
            "extensions": extensions
        }

    except Exception:
        return {}

                ext_body_off = off + 4

                extensions.append(str(ext_type))

                # Server Name (type 0)
                if ext_type == 0 and ext_body_off + 2 <= len(raw):
                    sn_list_len = _u16(raw, ext_body_off)
                    p = ext_body_off + 2
                    if p + 3 <= len(raw):
                        # parse first name
                        name_type = raw[p]
                        name_len = _u16(raw, p + 1)
                        p += 3
                        if p + name_len <= len(raw):
                            try:
                                sni = raw[p:p + name_len].decode('utf-8', errors='ignore')
                            except Exception:
                                sni = None

                # Supported Groups (elliptic curves) ext type 10 (0x000a)
                if ext_type == 10 and ext_body_off + 2 <= len(raw):
                    grp_len = _u16(raw, ext_body_off)
                    p = ext_body_off + 2
                    while p + 1 < ext_body_off + 2 + grp_len and p + 1 < len(raw):
                        grp = _u16(raw, p)
                        ec_list.append(str(grp))
                        p += 2

                # EC point formats (type 11)
                if ext_type == 11 and ext_body_off + 1 <= len(raw):
                    pf_len = raw[ext_body_off]
                    p = ext_body_off + 1
                    while p < ext_body_off + 1 + pf_len and p < len(raw):
                        ec_point_formats.append(str(raw[p]))
                        p += 1

                off = ext_body_off + ext_len

        # Build a JA3-like string: version,ciphers,extensions,elliptic_curves,ec_point_formats
        ja3_str = f"{tls_version},{'-'.join(ciphers)},{'-'.join(extensions)},{'-'.join(ec_list)},{'-'.join(ec_point_formats)}"
        ja3_hash = hashlib.md5(ja3_str.encode('utf-8')).hexdigest()

        return {
            'is_client_hello': True,
            'tls_version': tls_version,
            'ja3_raw': ja3_str,
            'ja3': ja3_hash,
            'sni': sni,
            'ciphers': ciphers,
            'extensions': extensions
        }

    except Exception:
        return {}

