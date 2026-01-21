input_filename as $filename |
($filename | split("/")[-1] | split(".json")[0]) as $name_from_file |
{ "ResourceTypes": (if .ResourceTypes then (.ResourceTypes? | map(.Id)) else null end),
  "Recipe": (if .Recipe then (
    .Recipe | {
      "Time": .TimeSeconds,
      "Items": ([.Input[]? | {
        "Item": (.ItemId // ("Type_" + .ResourceTypeId) // null),
        "Quantity": (.Quantity // 1)
      }] | if length > 0 then . else null end),
      "Outputs": (if .Output then [.Output[]? | {
        "Item": (.ItemId // ("Type_" + .ResourceTypeId) // null),
        "Quantity": (.Quantity // 1)
      }] else [{
        "Item": $name_from_file,
        "Quantity": 1
      }] end),
      "Stations": ([.BenchRequirement[]? | select(.Id != "Armory") | {
        "Station": (.Id // null),
        "TierLevel": (.RequiredTierLevel // 1)
      }] | if length > 0 then . else null end)
    }
  ) else null end)
} 
| del(select(.Recipe == null).Recipe)
| del(.ResourceTypes | select(. == null))