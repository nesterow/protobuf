package main

import (
	"fmt"
	"io/ioutil"
	"os"

	"google.golang.org/protobuf/encoding/protowire"
)

func main() {
	// 1. Read C3 message
	if _, err := os.Stat("c3_message.bin"); err == nil {
		fmt.Println("Go: Found c3_message.bin, decoding using protowire...")
		data, err := ioutil.ReadFile("c3_message.bin")
		if err != nil {
			panic(err)
		}

		for len(data) > 0 {
			num, typ, n := protowire.ConsumeTag(data)
			if n < 0 {
				panic("invalid tag")
			}
			data = data[n:]

			switch num {
			case 1: // ID (Varint)
				val, n := protowire.ConsumeVarint(data)
				if n < 0 {
					panic("invalid varint")
				}
				data = data[n:]
				fmt.Printf("Go Decoded ID: %d\n", val)
			case 2: // Name (Length-delimited)
				val, n := protowire.ConsumeBytes(data)
				if n < 0 {
					panic("invalid bytes")
				}
				data = data[n:]
				fmt.Printf("Go Decoded Name: %s\n", string(val))
			case 3: // Score (Fixed32)
				val, n := protowire.ConsumeFixed32(data)
				if n < 0 {
					panic("invalid fixed32")
				}
				data = data[n:]
				fmt.Printf("Go Decoded Score: 0x%08X\n", val)
			default:
				fmt.Printf("Go Decoded Unknown Field %d (Type: %d)\n", num, typ)
				n := protowire.ConsumeFieldValue(num, typ, data)
				if n < 0 {
					panic("invalid field value")
				}
				data = data[n:]
			}
		}
	} else {
		fmt.Println("Go: c3_message.bin not found yet.")
	}

	// 2. Encode a message in Go using protowire
	fmt.Println("Go: Encoding message using protowire...")
	var out []byte
	
	// ID: 1 (Varint) = 5678
	out = protowire.AppendTag(out, 1, protowire.VarintType)
	out = protowire.AppendVarint(out, 5678)
	
	// Name: 2 (Length-delimited) = "Go Protobuf"
	out = protowire.AppendTag(out, 2, protowire.BytesType)
	out = protowire.AppendBytes(out, []byte("Go Protobuf"))
	
	// Score: 3 (Fixed32) = 0x12345678
	out = protowire.AppendTag(out, 3, protowire.Fixed32Type)
	out = protowire.AppendFixed32(out, 0x12345678)

	fmt.Printf("ID: %d, Name: %s, Score: 0x%08X\n", 5678, "Go Protobuf", 0x12345678)
	err := ioutil.WriteFile("go_message.bin", out, 0644)
	if err != nil {
		panic(err)
	}
	fmt.Println("Go: Saved to go_message.bin")
}
