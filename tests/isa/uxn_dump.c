
/* Appended to a copy of uxncli.c: preset test data, print the final state. */
__attribute__((constructor)) static void test_init(void) {
	for(int i = 0; i < 16; i++) ram[i] = 0xa0 + i, ram[0x200 + i] = 0xb0 + i;
}
__attribute__((destructor)) static void test_dump(void) {
	static const int regions[] = {0x000, 0x140, 0x200};
	fprintf(stderr, "\nSTATE ;");
	for(int s = 0; s < 2; s++) {
		fprintf(stderr, " %d", ptr[s]);
		for(int i = 0; i < ptr[s]; i++) fprintf(stderr, " %02x", stk[s][i]);
		fprintf(stderr, " ;");
	}
	for(int r = 0; r < 3; r++)
		for(int i = 0; i < 16; i++) fprintf(stderr, " %02x", ram[regions[r] + i]);
	fprintf(stderr, "\n");
}
