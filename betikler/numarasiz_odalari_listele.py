"""Numarası eksik oda etiketlerini Markdown tablosu olarak yaz."""
import argparse
import json
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('etiket', type=Path)
    args = parser.parse_args()
    belge = json.loads(args.etiket.read_text(encoding='utf-8'))
    print('# Numarası eksik oda etiketleri\n')
    print('| Kat | Etiket kimliği |\n|---|---|')
    for oda in belge['regions']:
        if oda['type'] == 'room_candidate' and not oda.get('number', '').strip():
            kat = belge['floor'].replace('|', '\\|')
            kimlik = oda['id'].replace('|', '\\|')
            print(f'| {kat} | {kimlik} |')


if __name__ == '__main__':
    main()
