from html.parser import HTMLParser
import re
import time
import xml.etree.ElementTree as ET
from urllib.parse import urlsplit, urljoin
import httpx
from .db import MAX_BYTES

ID = r'(?:\d{4}\.\d{4,5}|[a-z][a-z.-]+(?:\.[A-Z]{2})?/\d{7})'
PATTERN = re.compile(rf'(?P<id>{ID})(?:v(?P<version>[1-9]\d*))?')
ALLOWED = {'arxiv.org', 'export.arxiv.org'}

class ImportFailure(ValueError):
    pass

def normalize(value: str):
    value = value.strip()
    if value.lower().startswith('arxiv:'):
        value = value[6:].strip()
    if '://' in value:
        u = urlsplit(value)
        if (u.scheme != 'https' or u.hostname not in ALLOWED or u.port not in (None, 443)
                or u.username or u.password or u.query or u.fragment):
            raise ValueError('仅支持 HTTPS arXiv 官方 abs/pdf 链接或 arXiv ID')
        match = re.fullmatch(r'/(?:abs|pdf)/(.+)', u.path)
        if not match:
            raise ValueError('arXiv 链接路径无效')
        value = match[1]
        if value.endswith('.pdf'):
            value = value[:-4]
    m = PATTERN.fullmatch(value)
    if not m:
        raise ValueError('arXiv ID 格式无效')
    base = m['id']
    # Modern identifiers encode YYMM; invalid months cannot be papers.
    if base[0].isdigit() and not 1 <= int(base[2:4]) <= 12:
        raise ValueError('arXiv ID 月份无效')
    version = int(m['version']) if m['version'] else None
    return {'arxiv_id': base, 'arxiv_version': version,
            'canonical': base + (f'v{version}' if version else '')}

def safe_url(url):
    u = urlsplit(url)
    if (u.scheme != 'https' or u.hostname not in ALLOWED or u.port not in (None, 443)
            or u.username or u.password or u.fragment
            or not (u.path.startswith('/pdf/') or u.path.startswith('/abs/') or u.path == '/api/query')):
        raise ImportFailure('arXiv 返回了不允许访问的重定向地址')
    return url

def fetch(client, url, limit, target=None, progress=lambda _: None):
    """Every redirect is checked before request; never follows arbitrary locations."""
    for _ in range(5):
        safe_url(url)
        with client.stream('GET', url, follow_redirects=False) as response:
            if response.status_code in (301, 302, 303, 307, 308):
                url = urljoin(url, response.headers.get('location', ''))
                safe_url(url)
                continue
            response.raise_for_status()
            if int(response.headers.get('content-length', '0')) > limit:
                raise ImportFailure('下载超过大小限制')
            total, chunks = 0, []
            started = time.monotonic()
            for chunk in response.iter_bytes(65536):
                if time.monotonic() - started > 180:
                    raise ImportFailure('arXiv 下载超过总时限')
                total += len(chunk)
                if total > limit:
                    raise ImportFailure('下载超过大小限制')
                if target:
                    target.write(chunk)
                else:
                    chunks.append(chunk)
                progress(total)
            return b''.join(chunks)
    raise ImportFailure('arXiv 重定向次数过多')

class _MetaParser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.meta: dict[str, list[str]] = {}

    def handle_starttag(self, tag, attrs):
        if tag.lower() != 'meta':
            return
        kv = dict(attrs)
        name = kv.get('name')
        content = kv.get('content')
        if name and content is not None:
            self.meta.setdefault(name.lower(), []).append(content.strip())


def _parse_abs_html(raw: bytes, payload: dict) -> dict:
    html_text = raw.decode('utf-8', errors='replace')
    parser = _MetaParser()
    parser.feed(html_text)
    meta = parser.meta
    cited_id = (meta.get('citation_arxiv_id') or [''])[0]
    if not cited_id:
        raise ImportFailure(f"arXiv 未找到论文 {payload['canonical']}，请检查编号是否正确")
    cited_base = normalize(cited_id)['arxiv_id']
    if cited_base != payload['arxiv_id']:
        raise ImportFailure('arXiv 返回的论文身份或版本不匹配')
    if payload['arxiv_version']:
        version = payload['arxiv_version']
    else:
        versions = [int(v) for v in re.findall(rf'/abs/{re.escape(cited_base)}v([1-9]\d*)', html_text)]
        version = max(versions) if versions else 1
    resolved = {'arxiv_id': cited_base, 'arxiv_version': version, 'canonical': f'{cited_base}v{version}'}
    title = ' '.join(((meta.get('citation_title') or [''])[0]).split()) or None
    authors = [a for a in meta.get('citation_author', []) if a]
    date_str = (meta.get('citation_date') or meta.get('citation_online_date') or [''])[0]
    year_m = re.match(r'(\d{4})', date_str)
    year = int(year_m.group(1)) if year_m else None
    doi = (meta.get('citation_doi') or [None])[0]
    return {**resolved, 'title': title, 'authors': authors, 'year': year, 'doi': doi}


def _metadata_from_api(client, payload: dict) -> dict:
    canonical = payload['canonical']
    raw = fetch(client, f'https://export.arxiv.org/api/query?id_list={canonical}', 2 * 1024 * 1024)
    ns = {'a': 'http://www.w3.org/2005/Atom', 'x': 'http://arxiv.org/schemas/atom'}
    entry = ET.fromstring(raw).find('a:entry', ns)
    if entry is None or entry.findtext('a:title', '', ns) == 'Error':
        raise ImportFailure('arXiv 未找到该论文')
    returned = entry.findtext('a:id', '', ns).rsplit('/abs/', 1)[-1]
    resolved = normalize(returned)
    if resolved['arxiv_id'] != payload['arxiv_id'] or (payload['arxiv_version'] and resolved['arxiv_version'] != payload['arxiv_version']):
        raise ImportFailure('arXiv 返回的论文身份或版本不匹配')
    return {**resolved, 'title': ' '.join(entry.findtext('a:title', '', ns).split()) or None,
            'authors': [a.findtext('a:name', '', ns) for a in entry.findall('a:author', ns)],
            'year': int(entry.findtext('a:published', '', ns)[:4]),
            'doi': entry.findtext('x:doi', None, ns)}


def _metadata_from_abs(client, payload: dict) -> dict:
    canonical = payload['canonical']
    try:
        raw = fetch(client, f'https://arxiv.org/abs/{canonical}', 2 * 1024 * 1024)
    except httpx.HTTPStatusError as exc:
        if exc.response.status_code == 404:
            raise ImportFailure(f'arXiv 未找到论文 {canonical}，请检查编号是否正确') from exc
        raise
    return _parse_abs_html(raw, payload)


def download(payload, target, progress, client=None):
    from .llm_provider import trust_system_proxy
    own = client is None
    client = client or httpx.Client(timeout=httpx.Timeout(30, connect=10), trust_env=trust_system_proxy(),
                                    headers={'User-Agent': 'PaperMindWorkspace/1.0 (https://github.com/wz123719/PaperMind-Open)'})
    try:
        try:
            info = _metadata_from_api(client, payload)
        except httpx.HTTPStatusError as exc:
            if exc.response.status_code in (403, 429) or exc.response.status_code >= 500:
                info = _metadata_from_abs(client, payload)
            else:
                raise
        with target.open('wb') as output:
            fetch(client, f"https://arxiv.org/pdf/{info['canonical']}", MAX_BYTES, output, progress)
        return info
    finally:
        if own:
            client.close()
