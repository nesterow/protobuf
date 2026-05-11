package main

import (
	"encoding/binary"
	"fmt"
	"io/ioutil"
	"os"
)

func main() {
	// 1. Read C3 message
	if _, err := os.Stat("c3_message.bin"); err == nil {
		fmt.Println("Go: Found c3_message.bin, decoding...")
		data, err := ioutil.ReadFile("c3_message.bin")
		if err != nil {
			panic(err)
		}

		pos := 0
		for pos < len(data) {
			tag, n := binary.Uvarint(data[pos:])
			pos += n
			fieldNum := tag >> 3
			wireType := tag & 0x7

			switch fieldNum {
			case 1: // ID (Varint)
				val, n := binary.Uvarint(data[pos:])
				pos += n
				fmt.Printf("Go Decoded ID: %d\n", val)
			case 2: // Name (Length-delimited)
				length, n := binary.Uvarint(data[pos:])
				pos += n
				val := string(data[pos : pos+int(length)])
				pos += int(length)
				fmt.Printf("Go Decoded Name: %s\n", val)
			case 3: // Score (Fixed32)
				val := binary.LittleEndian.Uint32(data[pos:])
				pos += 4
				fmt.Printf("Go Decoded Score: 0x%08X\n", val)
			default:
				fmt.Printf("Go Decoded Unknown Field %d (Wire: %d)\n", fieldNum, wireType)
				// We'd need to skip here if we wanted to be robust
				os.Exit(1)
			}
		}
	} else {
		fmt.Println("Go: c3_message.bin not found yet.")
	}

	// 2. Encode a message in Go
	fmt.Println("Go: Encoding message...")
	var buf []byte
	
	// ID: 1 (Varint) = 5678
	buf = append(buf, encodeVarint(1 << 3 | 0)...)
	buf = append(buf, encodeVarint(5678)...)
	
	// Name: 2 (Length-delimited) = "Go Protobuf"
	name := "Go Protobuf"
	buf = append(buf, encodeVarint(2 << 3 | 2)...)
	buf = append(buf, encodeVarint(uint64(len(name)))...)
	buf = append(buf, []byte(name)...)
	
	// Score: 3 (Fixed32) = 0x12345678
	buf = append(buf, encodeVarint(3 << 3 | 5)...)
	scoreBuf := make([]byte, 4)
	binary.LittleEndian.PutUint32(scoreBuf, 0x12345678)
	buf = append(buf, scoreBuf...)

	fmt.Printf("ID: %d, Name: %s, Score: 0x%08X\n", 5678, name, 0x12345678)
	err := ioutil.WriteFile("go_message.bin", buf, 0644)
	if err != nil {
		panic(err)
	}
	fmt.Println("Go: Saved to go_message.bin")
}

func encodeVarint(x uint64) []byte {
	var buf [10]byte
	n := binary.PutUvarint(buf[:], x)
	return buf[:n]
}
