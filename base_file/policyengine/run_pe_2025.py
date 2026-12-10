"""Apply 2024 tax and 2025 coverage law to the 2025 CPS ASEC."""
import run_pe

if __name__ == "__main__":
    run_pe.TAX_YEAR = 2024
    run_pe.COV_YEAR = 2025
    run_pe.main()
