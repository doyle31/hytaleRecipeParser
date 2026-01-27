input_filename as $filename |
($filename | split("/")[-1] | split(".json")[0]) as $name_from_file |
(if .Recipe then (
  .Recipe | {
    "Time": .TimeSeconds // 0,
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
      "TierLevel": (.RequiredTierLevel // 1),
      "Categories": (.Categories[] // null)
    }] | if length > 0 then . else null end)
  }
) else null end) as $recipe |
{
  "ResourceTypes": (if .ResourceTypes then (.ResourceTypes? | map(.Id)) else null end),
  "Recipe": $recipe,
  "lua_format": (if $recipe then {
    "input": ($recipe.Items | map("\(.Item),\(.Quantity)") | if . then . else [] end),
    "output": ($recipe.Outputs | map("\(.Item),\(.Quantity)")),
    "bench": ($recipe.Stations | map("\(.Station),\(.TierLevel),\(.Categories)")),
    "time": $recipe.Time
  } else null end)
} 
| del(select(.Recipe == null and .ResourceTypes == null))
| del(.ResourceTypes | select(. == null))