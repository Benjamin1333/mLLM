#!/usr/bin/env python3
"""
Xtream Codes API Reader
Reads channels and displays resolutions from an Xtream Codes IPTV service.
"""

import requests
import json
import sys
from collections import defaultdict

# === CONFIGURATION ===
SERVER = "http://pearlhost2.one"
USERNAME = "mma1z38gi3ky0i"
PASSWORD = "pge01x65lze125"

def get_api_url(action=None):
    """Build API URL with optional action parameter."""
    base = f"{SERVER}/player_api.php?username={USERNAME}&password={PASSWORD}"
    if action:
        base += f"&action={action}"
    return base

def fetch_json(url):
    """Fetch JSON from URL."""
    try:
        response = requests.get(url, timeout=30)
        response.raise_for_status()
        return response.json()
    except requests.RequestException as e:
        print(f"Error: {e}")
        return None

def get_account_info():
    """Get account information."""
    print("=" * 60)
    print("ACCOUNT INFO")
    print("=" * 60)

    data = fetch_json(get_api_url())
    if not data:
        return False

    user_info = data.get("user_info", {})
    server_info = data.get("server_info", {})

    print(f"Username:       {user_info.get('username', 'N/A')}")
    print(f"Status:         {user_info.get('status', 'N/A')}")
    print(f"Exp. Date:      {user_info.get('exp_date', 'N/A')}")
    print(f"Active Cons:    {user_info.get('active_cons', 'N/A')}")
    print(f"Max Cons:       {user_info.get('max_connections', 'N/A')}")
    print(f"Created:        {user_info.get('created_at', 'N/A')}")
    print(f"Server URL:     {server_info.get('url', 'N/A')}")
    print(f"Server Port:    {server_info.get('port', 'N/A')}")
    print(f"Timezone:       {server_info.get('timezone', 'N/A')}")

    return True

def get_live_categories():
    """Get live TV categories."""
    print("\n" + "=" * 60)
    print("LIVE TV CATEGORIES")
    print("=" * 60)

    data = fetch_json(get_api_url("get_live_categories"))
    if not data:
        return {}

    categories = {}
    for cat in data:
        cat_id = cat.get("category_id")
        cat_name = cat.get("category_name", "Unknown")
        categories[cat_id] = cat_name
        print(f"  [{cat_id:>4}] {cat_name}")

    print(f"\nTotal: {len(categories)} categories")
    return categories

def get_live_streams(categories):
    """Get all live streams and analyze resolutions."""
    print("\n" + "=" * 60)
    print("LIVE CHANNELS")
    print("=" * 60)

    data = fetch_json(get_api_url("get_live_streams"))
    if not data:
        return

    # Group by category
    by_category = defaultdict(list)
    resolutions = defaultdict(int)

    for stream in data:
        cat_id = stream.get("category_id")
        by_category[cat_id].append(stream)

        # Detect resolution from name
        name = stream.get("name", "").upper()
        if "4K" in name or "UHD" in name or "2160" in name:
            resolutions["4K/UHD"] += 1
        elif "FHD" in name or "1080" in name:
            resolutions["FHD (1080p)"] += 1
        elif "HD" in name or "720" in name:
            resolutions["HD (720p)"] += 1
        elif "SD" in name or "576" in name or "480" in name:
            resolutions["SD"] += 1
        else:
            resolutions["Unknown"] += 1

    # Print channels per category
    print("\nChannels per category:")
    print("-" * 40)
    for cat_id, streams in sorted(by_category.items(), key=lambda x: len(x[1]), reverse=True):
        cat_name = categories.get(cat_id, f"Category {cat_id}")
        print(f"  {cat_name[:35]:<35} {len(streams):>5} channels")

    # Print resolution statistics
    print("\n" + "=" * 60)
    print("RESOLUTION STATISTICS")
    print("=" * 60)
    for res, count in sorted(resolutions.items(), key=lambda x: x[1], reverse=True):
        bar = "█" * (count // 50) or "▏"
        print(f"  {res:<15} {count:>6}  {bar}")

    print(f"\nTotal: {len(data)} live channels")

    # Show sample channels
    print("\n" + "=" * 60)
    print("SAMPLE CHANNELS (first 20)")
    print("=" * 60)
    for stream in data[:20]:
        name = stream.get("name", "Unknown")[:40]
        stream_id = stream.get("stream_id", "N/A")
        cat_id = stream.get("category_id")
        cat_name = categories.get(cat_id, "?")[:15]
        print(f"  [{stream_id:>6}] {name:<40} ({cat_name})")

def get_vod_categories():
    """Get VOD (movies) categories."""
    print("\n" + "=" * 60)
    print("VOD CATEGORIES (Movies)")
    print("=" * 60)

    data = fetch_json(get_api_url("get_vod_categories"))
    if not data:
        return {}

    categories = {}
    for cat in data:
        cat_id = cat.get("category_id")
        cat_name = cat.get("category_name", "Unknown")
        categories[cat_id] = cat_name
        print(f"  [{cat_id:>4}] {cat_name}")

    print(f"\nTotal: {len(categories)} VOD categories")
    return categories

def get_series_categories():
    """Get series categories."""
    print("\n" + "=" * 60)
    print("SERIES CATEGORIES")
    print("=" * 60)

    data = fetch_json(get_api_url("get_series_categories"))
    if not data:
        return {}

    categories = {}
    for cat in data:
        cat_id = cat.get("category_id")
        cat_name = cat.get("category_name", "Unknown")
        categories[cat_id] = cat_name
        print(f"  [{cat_id:>4}] {cat_name}")

    print(f"\nTotal: {len(categories)} series categories")
    return categories

def get_vod_count():
    """Get total VOD count."""
    data = fetch_json(get_api_url("get_vod_streams"))
    if data:
        print(f"\nTotal VOD (Movies): {len(data)}")

        # Resolution stats for VOD
        resolutions = defaultdict(int)
        for vod in data:
            name = vod.get("name", "").upper()
            if "4K" in name or "UHD" in name or "2160" in name:
                resolutions["4K/UHD"] += 1
            elif "1080" in name:
                resolutions["1080p"] += 1
            elif "720" in name:
                resolutions["720p"] += 1
            else:
                resolutions["Other"] += 1

        print("VOD Resolution breakdown:")
        for res, count in sorted(resolutions.items(), key=lambda x: x[1], reverse=True):
            print(f"  {res:<15} {count:>6}")

def get_series_count():
    """Get total series count."""
    data = fetch_json(get_api_url("get_series"))
    if data:
        print(f"\nTotal Series: {len(data)}")

def main():
    """Main function."""
    print("\n" + "=" * 60)
    print("  XTREAM CODES IPTV ANALYZER")
    print("=" * 60)
    print(f"Server: {SERVER}")
    print(f"User:   {USERNAME}")
    print("=" * 60)

    # Get account info first
    if not get_account_info():
        print("\nFailed to connect. Check credentials or try again.")
        sys.exit(1)

    # Get categories and streams
    live_cats = get_live_categories()
    get_live_streams(live_cats)

    vod_cats = get_vod_categories()
    get_vod_count()

    series_cats = get_series_categories()
    get_series_count()

    print("\n" + "=" * 60)
    print("DONE")
    print("=" * 60)

if __name__ == "__main__":
    main()
