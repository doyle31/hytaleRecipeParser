#!/bin/bash

JQ_FILTER="parser.jq"
DEST_DIR="./output"
LUA_OUTPUT="$DEST_DIR/recipes.lua"

show_usage() {
    echo "Usage: $0 -s DIR [OPTIONS]"
    echo "Options:"
    echo "  -s, --source DIR        Source directory (the unzipped assets folder)"
    echo "  -d, --dest DIR          Destination directory (default: $DEST_DIR)"
    echo "  -f, --filter FILE       JQ filter file (default: $JQ_FILTER)"
    echo "  -h, --help              Show this help message"
    echo ""
    echo "Example:"
    echo "  $0 -s /path/to/assets/folder -d ./output -f parser.jq"
}

while [[ $# -gt 0 ]]; do
    case $1 in
        -s|--source)
            SOURCE_DIR_BASE="$2"
            shift 2
            ;;
        -d|--dest)
            DEST_DIR="$2"
            shift 2
            ;;
        -f|--filter)
            JQ_FILTER="$2"
            shift 2
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

SOURCE_DIR="$SOURCE_DIR_BASE/Server/Item/Items"

echo "Using directories:"
echo "  Source: $SOURCE_DIR"
echo "  Destination: $DEST_DIR"
echo "  JQ Filter: $JQ_FILTER"
echo ""

if [[ ! -f "$JQ_FILTER" ]]; then
    echo "Error: $JQ_FILTER not found"
    exit 1
fi

if [[ ! -d "$SOURCE_DIR" ]]; then
    show_usage
    exit 1
fi

if command -v jq >/dev/null 2>&1; then
    echo "jq is installed"
else
    echo "Error: jq is not installed"
    exit 1
fi

mkdir -p "$DEST_DIR"
mkdir -p "$DEST_DIR/ResourceTypes"

show_progress() {
    local current=$1
    local total=$2
    local filename=$3
    local width=50
    local percentage=$((current * 100 / total))
    local completed=$((current * width / total))
    local remaining=$((width - completed))
    
    printf "\r\033[K["
    printf "%*s" $completed | tr ' ' '='
    printf "%*s" $remaining | tr ' ' '-'
    printf "] %d%% (%d/%d) %s" $percentage $current $total "$(basename "$filename")"
}

echo
echo "Counting files..."
total_files=$(find "$SOURCE_DIR" -name "*.json" -type f | wc -l)
echo "Found $total_files files to process"

echo "recipes = {" > "$LUA_OUTPUT"

current_file=0
recipe_index=1

find "$SOURCE_DIR" -name "*.json" -type f | while read -r file; do
    ((current_file++))
    
    show_progress $current_file $total_files "$file"
    
    relative_path="${file#$SOURCE_DIR/}"
    dest_file="$DEST_DIR/$relative_path"
    dest_dir="$(dirname "$dest_file")"
    
    mkdir -p "$dest_dir"
    
    processed_json=$(jq -f "$JQ_FILTER" --arg input_filename "$file" "$file" 2>/dev/null)
 
    if [[ $? -eq 0 && -n "$processed_json" ]]; then
        has_lua_format=$(echo "$processed_json" | jq -r '.lua_format // empty' 2>/dev/null)
        
        if [[ "$processed_json" != "{}" && -n "$has_lua_format" ]]; then
            resource_types=$(echo "$processed_json" | jq -r '.ResourceTypes[]? // empty' 2>/dev/null)
            
            echo "$processed_json" | jq 'del(.lua_format)' > "$dest_file"
            lua_entry=$(
              INDEX=$recipe_index \
              jq -r '.lua_format |
                "  [\($ENV.INDEX)] = {input={\((.input // [])  | map("\"\(.)\"") | join(","))},output={\((.output // []) | map("\"\(.)\"") | join(","))},bench={\((.bench // [])  | map("\"\(.)\"") | join(","))},time=\(.time)}"' \
                <<<"$processed_json" 2>/dev/null
            )

            if [[ -n "$lua_entry" && "$lua_entry" != "null" ]]; then
                echo "$lua_entry," >> "$LUA_OUTPUT"
                ((recipe_index++))
            fi
            
            if [[ -n "$resource_types" ]]; then
                item_name=$(basename "$file" .json)
                
                while IFS= read -r resource_type; do
                    if [[ -n "$resource_type" && "$resource_type" != "null" ]]; then
                        resource_file="$DEST_DIR/ResourceTypes/${resource_type}.json"
                        if [[ ! -f "$resource_file" ]]; then
                            echo "[]" > "$resource_file"
                        fi
                        
                        temp_file=$(mktemp)
                        jq --arg item_name "$item_name" 'if . | index($item_name) then . else . + [$item_name] end' "$resource_file" > "$temp_file" 2>/dev/null
                        mv "$temp_file" "$resource_file"
                    fi
                done <<< "$resource_types"
            fi
        fi
    fi
done

echo "" >> "$LUA_OUTPUT"
echo "}" >> "$LUA_OUTPUT"

echo
echo "Processing complete!"
echo "Lua recipes saved in: $LUA_OUTPUT"
echo "Resource type collections saved in: $DEST_DIR/ResourceTypes"