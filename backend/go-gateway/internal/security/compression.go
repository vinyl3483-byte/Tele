package security

import (
	"bytes"
	"compress/flate"
	"io"
)

var (
	magicCompressed = []byte{'T', 'F', 'Z', '1'}
	magicRaw        = []byte{'T', 'F', 'Z', '0'}
)

// CompressPayload aggressively compresses bytes using DEFLATE BestCompression (level 9).
// Only uses compressed framing when it strictly saves bytes; otherwise uses raw TFZ0 framing.
func CompressPayload(raw []byte) []byte {
	if len(raw) == 0 {
		return nil
	}
	var buf bytes.Buffer
	w, err := flate.NewWriter(&buf, flate.BestCompression)
	if err != nil {
		out := make([]byte, len(magicRaw)+len(raw))
		copy(out, magicRaw)
		copy(out[len(magicRaw):], raw)
		return out
	}
	if _, err := w.Write(raw); err != nil {
		_ = w.Close()
		out := make([]byte, len(magicRaw)+len(raw))
		copy(out, magicRaw)
		copy(out[len(magicRaw):], raw)
		return out
	}
	_ = w.Close()
	comp := buf.Bytes()
	if len(comp) < len(raw) {
		out := make([]byte, len(magicCompressed)+len(comp))
		copy(out, magicCompressed)
		copy(out[len(magicCompressed):], comp)
		return out
	}
	out := make([]byte, len(magicRaw)+len(raw))
	copy(out, magicRaw)
	copy(out[len(magicRaw):], raw)
	return out
}

// DecompressPayload transparently handles TFZ1 (DEFLATE), TFZ0 (raw), and legacy unframed payloads.
func DecompressPayload(data []byte) ([]byte, error) {
	if len(data) >= 4 && bytes.Equal(data[:4], magicCompressed) {
		r := flate.NewReader(bytes.NewReader(data[4:]))
		defer func() { _ = r.Close() }()
		// Cap decompressed size at 32 MiB to guard against compression bombs
		out, err := io.ReadAll(io.LimitReader(r, 32*1024*1024))
		if err != nil {
			return nil, err
		}
		return out, nil
	}
	if len(data) >= 4 && bytes.Equal(data[:4], magicRaw) {
		cp := make([]byte, len(data)-4)
		copy(cp, data[4:])
		return cp, nil
	}
	return data, nil
}

// EncryptAtRestCompressed aggressively compresses plaintext before sealing with AES-256-GCM.
func EncryptAtRestCompressed(key [32]byte, plaintext []byte, aad string) ([]byte, error) {
	packed := CompressPayload(plaintext)
	return EncryptAtRest(key, packed, aad)
}

// DecryptAtRestCompressed decrypts AES-256-GCM ciphertext and inflates TFZ1 payloads if present.
func DecryptAtRestCompressed(key [32]byte, ciphertext []byte, aad string) ([]byte, error) {
	packed, err := DecryptAtRest(key, ciphertext, aad)
	if err != nil {
		return nil, err
	}
	return DecompressPayload(packed)
}
