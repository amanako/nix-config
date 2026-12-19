"""Generate DWARF line information for a MASM program from a UASM listing.

UASM cannot write line information to ELF files, but its listing has the address
of every source line. Prints GNU assembler source, whose object has to be linked
before the program's own, so that both start at the same address.

Usage: line-info.py SOURCE LISTING ADDRESS_SIZE
"""

import json
import re
import sys

# Address, then the assembled bytes, then the source text at a fixed column.
ADDRESS = re.compile(r"[0-9A-F]{8}(?=  )")
TEXT_COLUMN = 32
# Macro, include and generated lines have a marker between the bytes and the text.
UNMARKED = re.compile(r"(  [0-9A-F]+)? *")
SEGMENT = re.compile(r"\*\s+(\S+) (segment|ends)\b", re.IGNORECASE)


def squash(text):
    return "".join(text.split())


def read_source(path):
    """Return (first line number, squashed text), with `\\` continuations joined."""
    lines = []
    start, joined = None, ""
    with open(path, encoding="latin-1") as file:
        for number, line in enumerate(file, 1):
            start = start or number
            line = line.rstrip()
            if line.endswith("\\"):
                joined += line[:-1]
                continue
            lines.append((start, squash(joined + line)))
            start, joined = None, ""
    return lines


def candidates(line):
    """Yield possible (address, text) readings of a listing line.

    The text is None if it is not from the source file itself. The line after a generated procedure prologue can have remains of the prologue
    in front of it, so the first address is not always the right one.
    """
    for match in ADDRESS.finditer(line):
        column = match.start() + TEXT_COLUMN
        own = UNMARKED.fullmatch(line[match.end() : column])
        yield int(match.group(), 16), squash(line[column:]) if own else None


def read_rows(source, listing):
    """Map addresses in the code segment to source lines."""
    rows, end = {}, 0
    segment, position, current = None, 0, None
    with open(listing, encoding="latin-1") as file:
        for line in file:
            line = line.rstrip("\n")
            if line == "Macros:":
                break

            if change := SEGMENT.search(line):
                name, action = change.groups()
                segment = name.upper() if action.lower() == "segment" else None

            found = list(candidates(line))
            own = not line[:TEXT_COLUMN].strip()
            readings = found or [(None, squash(line[TEXT_COLUMN:]) if own else None)]
            for address, text in readings:
                index = next(
                    (
                        index
                        for index in range(position, len(source))
                        if text and source[index][1] == text
                    ),
                    None,
                )
                if index is not None:
                    position, current = index + 1, source[index][0]
                    found = [(address, text)] if found else []
                    break

            if segment == "_TEXT" and found:
                address = found[0][0]
                end = max(end, address)
                if current is not None:
                    rows[address] = current

    rows.pop(end, None)
    return sorted(rows.items()), end


def main():
    path, listing, address_size = sys.argv[1], sys.argv[2], int(sys.argv[3])
    rows, end = read_rows(read_source(path), listing)
    address = {4: ".long", 8: ".quad"}[address_size]
    name = json.dumps(path, ensure_ascii=False)

    print(f"""
        .text
    .Lcode:

        .section .debug_abbrev, "", @progbits
    abbrev:
        .uleb128 1, 0x11    # DW_TAG_compile_unit
        .byte 0             # no children
        .uleb128 0x13, 0x05 # DW_AT_language, DW_FORM_data2
        .uleb128 0x03, 0x08 # DW_AT_name, DW_FORM_string
        .uleb128 0x10, 0x17 # DW_AT_stmt_list, DW_FORM_sec_offset
        .uleb128 0x11, 0x01 # DW_AT_low_pc, DW_FORM_addr
        .uleb128 0x12, 0x06 # DW_AT_high_pc, DW_FORM_data4
        .uleb128 0, 0
        .byte 0

        .section .debug_info, "", @progbits
        .long info_end - info_start
    info_start:
        .short 4
        .long abbrev
        .byte {address_size}
        .uleb128 1
        .short 0x8001       # DW_LANG_Mips_Assembler, used for all assembly
        .string {name}
        .long lines
        {address} .Lcode
        .long {end}
    info_end:

        .section .debug_line, "", @progbits
    lines:
        .long lines_end - lines_start
    lines_start:
        .short 4
        .long header_end - header_start
    header_start:
        .byte 1, 1, 1, -5, 14, 13
        .byte 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1
        .byte 0             # no include directories
        .string {name}
        .uleb128 0, 0, 0
        .byte 0
    header_end:""")

    previous = 1
    for offset, line in [*rows, (end, None)]:
        print(f"    .byte 0, {address_size + 1}, 2")  # DW_LNE_set_address
        print(f"    {address} .Lcode + {offset}")
        if line is not None:
            print("    .byte 3")  # DW_LNS_advance_line
            print(f"    .sleb128 {line - previous}")
            print("    .byte 1")  # DW_LNS_copy
            previous = line
    print("    .byte 0, 1, 1")  # DW_LNE_end_sequence
    print("lines_end:")


if __name__ == "__main__":
    main()
