# Références de design

## Version 2.0 : la maison dans la barre de menus (décembre 2026)

**Direction retenue** : garder le design existant (`DesignSystem.swift`) sans second
système. Un appareil est une ligne, comme une lampe : icône, nom, état en clair, action
principale à droite. Les réglages fins s'ouvrent sous la ligne.

| Source | Consulté | Retenu |
| - | - | - |
| 21st | [Climate Dial](https://21st.dev/@emiralbayrak038/components/climate-dial), [Smart home dashboard](https://21st.dev/@codeandchill/components/glass-smart-home-dashboard), Temperature Control Slider, Switch List Card | Les modes en rangée sous la température. Le grand cadran est écarté : trop haut pour un popover de 410 points, et moins précis que deux boutons |
| Refero | Recherche d'écrans domotique | Rien de pertinent |
| Subframe | Recherche d'inspiration | Rien de pertinent : uniquement des landing pages |
| Palate | Recherche, 4 résultats | Rien de pertinent |
| Bencho | Registre public | Rien d'adaptable : blocs React, l'app est en SwiftUI |

Aucun code, texte ni visuel n'a été repris de ces sources.
