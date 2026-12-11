# Fotos de fondo: fuentes y licencias

Fotos base para los fondos de cada ambiente (ver el documento "Emboque de a Dos: diseño de ambientes").
Todas son **CC0 o dominio público**: se pueden usar, modificar y publicar sin pedir permiso ni dar crédito.
Igual se anota de dónde salió cada una, por si alguien pregunta.

Esta carpeta tiene `.gdignore`: Godot no la importa ni la exporta. Son material de trabajo para diseño;
lo que se use en el juego se procesa (paleta, desenfoque, recorte) y se guarda en `assets/entorno/<ambiente>/`
con `tools/ambientes/hacer_ambientes.py`. Están en JPG de calidad 95 (antes PNG: pesaban 7 veces más; los fondos
que salen de ellas no cambian a simple vista). Solo quedan las que usan los scripts; las que se bajaron y no se
usaron están al final, en "Descartadas", por si se quieren volver a bajar.

Prefijos: `lejana_` capa lejana · `media_` capa media (para recortar tramos) · `textura_` se repite sin costura · `ref_` referencia de ambiente.
Las vistas de Poly Haven salen de sus panoramas (HDRI) proyectados a 1920×1080; las texturas son de 2048×2048.

## Estantes

| Archivo | Qué es | Fuente | Licencia |
|---|---|---|---|
| `ref_ventana_cortina.jpg` | Ventana con cortina y luz de día (La ventana) | [lythwood_room](https://polyhaven.com/a/lythwood_room) | CC0 |
| `ref_pared_cuadros.jpg` | Pared cálida con cuadros y repisa | [lythwood_room](https://polyhaven.com/a/lythwood_room) | CC0 |
| `textura_painted_plaster_wall.jpg` | Pared pintada con textura de rodillo (se repite sin costura) | [painted_plaster_wall](https://polyhaven.com/a/painted_plaster_wall) | CC0 |
| `media_libros_de_frente.jpg` | Fila de libros de frente | [Boekenplank_Het_Aanzien_van%E2%80%A6.jpg](https://commons.wikimedia.org/wiki/File:Boekenplank_Het_Aanzien_van%E2%80%A6.jpg) | CC0 |
| `media_librero.jpg` | Librero con libros | [Book_shop_(34894342202).jpg](https://commons.wikimedia.org/wiki/File:Book_shop_(34894342202).jpg) | CC0 |

## Patio

| Archivo | Qué es | Fuente | Licencia |
|---|---|---|---|
| `lejana_seto_cielo_nublado.jpg` | Seto alto recortado contra cielo nublado | [quadrangle_cloudy](https://polyhaven.com/a/quadrangle_cloudy) | CC0 |
| `textura_weathered_planks.jpg` | Tablas gastadas (cerco) (se repite sin costura) | [weathered_planks](https://polyhaven.com/a/weathered_planks) | CC0 |
| `textura_concrete_block_wall.jpg` | Bloques de cemento (pandereta) (se repite sin costura) | [concrete_block_wall](https://polyhaven.com/a/concrete_block_wall) | CC0 |
| `textura_bark_platanus.jpg` | Corteza gris de plátano oriental (se repite sin costura) | [bark_platanus](https://polyhaven.com/a/bark_platanus) | CC0 |
| `lejana_arbol_cielo_blanco.jpg` | Árbol contra cielo blanco | [Verdant_tree_canopy_in_the_overcast_sky.jpg](https://commons.wikimedia.org/wiki/File:Verdant_tree_canopy_in_the_overcast_sky.jpg) | CC0 |

## Calle

| Archivo | Qué es | Fuente | Licencia |
|---|---|---|---|
| `lejana_cerros_pueblo.jpg` | Pueblo entre cerros con cielo nublado | [kloetzle_blei](https://polyhaven.com/a/kloetzle_blei) | CC0 |
| `textura_cobblestone_floor_04.jpg` | Adoquín (se repite sin costura) | [cobblestone_floor_04](https://polyhaven.com/a/cobblestone_floor_04) | CC0 |
| `textura_brushed_concrete.jpg` | Cemento (solera) (se repite sin costura) | [brushed_concrete](https://polyhaven.com/a/brushed_concrete) | CC0 |
| `media_hilera_frontal.jpg` | Hilera de casas pareadas de frente, con techos y cielo (vista recta, sin inclinar la cámara; la usa el fondo de la Calle) | [urban_street_03](https://polyhaven.com/a/urban_street_03) | CC0 |

## Bodega

| Archivo | Qué es | Fuente | Licencia |
|---|---|---|---|
| `lejana_muro_humedad.jpg` | Muro con manchas de humedad y pintura saltada | [garage](https://polyhaven.com/a/garage) | CC0 |
| `textura_concrete_wall_006.jpg` | Muro de cemento sucio (se repite sin costura) | [concrete_wall_006](https://polyhaven.com/a/concrete_wall_006) | CC0 |
| `media_estante_cajones.jpg` | Estante de frente con cajoncitos, cajas y botellas (lo usa el fondo de la Bodega) | [small_workshop](https://polyhaven.com/a/small_workshop) | CC0 |
| `perfil_aluminio.jpg` | Riel de aluminio ranurado (perfil T) visto de lado, enderezado y recortado de la foto (da el grano de los perfiles de los muros de la Bodega; la forma la dibuja el generador) | [Hilti_Schienen_Eckverbinder_85°.jpg](https://commons.wikimedia.org/wiki/File:Hilti_Schienen_Eckverbinder_85%C2%B0.jpg) | CC0 |

## Para seguir buscando

- Poly Haven (texturas, panoramas y modelos 3D, todo CC0): https://polyhaven.com
- ambientCG (texturas CC0): https://ambientcg.com
- Wikimedia Commons, filtrando por licencia CC0 o dominio público: https://commons.wikimedia.org

## Descartadas

No están en la carpeta (no se usaron). Se pueden volver a bajar del enlace.

| Archivo | Qué es | Fuente | Licencia |
|---|---|---|---|
| `estantes/textura_plastered_wall_04` | Pared enlucida de interior (se repite sin costura) | [plastered_wall_04](https://polyhaven.com/a/plastered_wall_04) | CC0 |
| `patio/lejana_seto_cielo_nublado_b` | Seto alto, otra vista | [quadrangle_cloudy](https://polyhaven.com/a/quadrangle_cloudy) | CC0 |
| `patio/lejana_parque_arboles` | Copas de árboles de parque, nublado (follaje otoñal) | [tiergarten](https://polyhaven.com/a/tiergarten) | CC0 |
| `patio/lejana_arbustos` | Arbustos y troncos delgados, nublado | [whipple_creek_regional_park_01](https://polyhaven.com/a/whipple_creek_regional_park_01) | CC0 |
| `patio/ref_jardin_tronco` | Jardín con troncos y arbustos, día soleado | [garden_nook](https://polyhaven.com/a/garden_nook) | CC0 |
| `patio/lejana_copa_cielo_nublado` | Copa de árbol contra cielo nublado | [Dense_Forest_Tree_Canopy.jpg](https://commons.wikimedia.org/wiki/File:Dense_Forest_Tree_Canopy.jpg) | CC0 |
| `calle/lejana_cerros` | Cerros y cielo nublado, sin casas | [kloetzle_blei](https://polyhaven.com/a/kloetzle_blei) | CC0 |
| `calle/media_fachadas_hilera` | Hilera de casas de frente, nublado | [urban_street_03](https://polyhaven.com/a/urban_street_03) | CC0 |
| `calle/media_fachada_postigos` | Fachada estucada con postigos verdes, de frente | [vignaioli](https://polyhaven.com/a/vignaioli) | CC0 |
| `calle/media_casas_colores` | Casas de colores en pendiente, nublado | [vignaioli](https://polyhaven.com/a/vignaioli) | CC0 |
| `calle/media_casa_reja` | Casa con reja de madera y adoquín | [cobblestone_parish_road](https://polyhaven.com/a/cobblestone_parish_road) | CC0 |
| `calle/textura_blue_plaster_weathered` | Estuco azul gastado (fachada) (se repite sin costura) | [blue_plaster_weathered](https://polyhaven.com/a/blue_plaster_weathered) | CC0 |
| `calle/textura_yellow_plaster_02` | Estuco amarillo (fachada) (se repite sin costura) | [yellow_plaster_02](https://polyhaven.com/a/yellow_plaster_02) | CC0 |
| `calle/textura_painted_metal_shutter` | Cortina metálica pintada (se repite sin costura) | [painted_metal_shutter](https://polyhaven.com/a/painted_metal_shutter) | CC0 |
| `bodega/media_repisas_cachureos` | Repisas metálicas con tarros y cachureos, de frente | [garage](https://polyhaven.com/a/garage) | CC0 |
| `bodega/media_repisas_frascos` | Repisas con frascos y cajas bajo techo de zinc | [small_workshop](https://polyhaven.com/a/small_workshop) | CC0 |
| `bodega/media_racks_madera` | Racks de madera de un taller | [carpentry_shop_01](https://polyhaven.com/a/carpentry_shop_01) | CC0 |
| `bodega/textura_corrugated_iron_02` | Plancha de zinc (se repite sin costura) | [corrugated_iron_02](https://polyhaven.com/a/corrugated_iron_02) | CC0 |
| `bodega/textura_worn_plaster_wall` | Muro gastado (se repite sin costura) | [worn_plaster_wall](https://polyhaven.com/a/worn_plaster_wall) | CC0 |
| `bodega/textura_rusty_metal_shutter` | Persiana metálica oxidada (se repite sin costura) | [rusty_metal_shutter](https://polyhaven.com/a/rusty_metal_shutter) | CC0 |
| `bodega/media_archivo_estantes` | Pasillo de archivo con estantes y cajas | [Archive_storage_(Unsplash).jpg](https://commons.wikimedia.org/wiki/File:Archive_storage_(Unsplash).jpg) | CC0 |
| `bodega/ref_cuarto_cachureos` | Cuarto lleno de cachureos | [Cuarto_para_guardar_cosas.jpg](https://commons.wikimedia.org/wiki/File:Cuarto_para_guardar_cosas.jpg) | CC0 |
