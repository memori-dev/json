# json

### parse
blazingly slow and wildly untested

### gen
generates type declarations for this parser

UNDERGOING REWRITE TO SPLIT TYPE GENERATION FROM TYPE MERGING AND MANIPULATION
NOT CURRENTLY UP TO DATE WITH THE PARSER

### deinit
convenience function to free all memory allocated by the parser
NOT CURRENTLY UP TO DATE WITH THE PARSER

### pretty print
pretty printer
NOT CURRENTLY UP TO DATE WITH THE PARSER

### todo
* finish gen rewrite
	* update gen to take a writer
* update deinit

### resources
* Parsing JSON Really Quickly: Lessons Learned https://www.youtube.com/watch?v=wlvKAT7SZIQ
* A Fast, Compliant JSON Pull Parser for Writing Robust Applications - Jonathan Müller - CppCon 2023 https://www.youtube.com/watch?v=_GrHKyUYyRc
* simdjson
	* Parsing JSON at Gigabytes per Second with simdjson https://www.youtube.com/watch?v=vd9J9PPmAMM
	* https://ziggit.dev/t/zimdjson-parsing-gigabytes-of-json-per-second-zig-port-of-simdjson-with-fundamental-features/9203
* I wrote my own JSON parser. Also, JSON is a terrible standard. https://www.youtube.com/watch?v=HVl1GWhyx3E
* Boost.Parser (Part 1 of 2) - A Parser Combinator Library for C++ - Zach Laine - C++Now 2024 https://www.youtube.com/watch?v=lnsAi_bWNpI
