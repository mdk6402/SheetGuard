"""Generate reproducible synthetic CSV/XLSX pairs. Only generation needs XlsxWriter."""
import csv
from datetime import datetime
from decimal import Decimal
from pathlib import Path
from zipfile import ZipFile

import xlsxwriter

OUT = Path(__file__).resolve().parents[1] / "_build" / "bench"
HEADER = ["SKU", "商品", "标价_元", "库存", "备注"]


def generate(size, current):
    stem = f"{size}-{'after' if current else 'before'}"
    excel = OUT / (stem + ".xlsx")
    with (OUT / (stem + ".csv")).open("w", encoding="utf-8", newline="") as text, \
            xlsxwriter.Workbook(excel, {"constant_memory": True, "tmpdir": str(OUT)}) as book:
        book.set_properties({"created": datetime(2026, 1, 1)})
        sheet = book.add_worksheet("价目表")
        writer = csv.writer(text)
        writer.writerow(HEADER)
        sheet.write_row(0, 0, HEADER)
        for i in range(1, size + 1):
            # Reversing the price column moves every price, but no whole rows.
            cents = 1000 + (i if current else size + 1 - i)
            edited = current and i % 100 == 0
            note = '换包装,"新版"' if edited else "常规"
            row = [f"{i:08}", f"商品{i}", f"{cents // 100}.{cents % 100:02}",
                   i % 500 + int(edited), note]
            writer.writerow(row)
            # Decimal prevents the writer serializing e.g. 99.98 as 99.98999999999999.
            row[2] = Decimal(row[2])
            sheet.write_row(i, 0, row)
    with ZipFile(excel) as package:
        print(stem, "worksheet XML bytes:", package.getinfo("xl/worksheets/sheet1.xml").file_size)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for count in (10_000, 100_000):
        for changed in (False, True):
            generate(count, changed)
